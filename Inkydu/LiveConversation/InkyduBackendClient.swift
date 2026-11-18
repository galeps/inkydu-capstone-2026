import Foundation
import Security

/// Installation credentials only. No child names, speech, or transcripts enter
/// this store. Credentials stay on this device and do not migrate via backups.
enum BackendCredentialStore {
    nonisolated struct Connection: Codable, Hashable, Sendable {
        let baseURL: URL
        let credential: String
        let deviceID: String
    }

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.inkydu.app.backend",
        kSecAttrAccount as String: "installation"
    ]

    static func read() -> Connection? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Connection.self, from: data)
    }

    static func save(_ connection: Connection) throws {
        let data = try JSONEncoder().encode(connection)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            attributes.forEach { item[$0.key] = $0.value }
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
                throw InkyduBackendClient.BackendUnavailable()
            }
        } else if status != errSecSuccess {
            throw InkyduBackendClient.BackendUnavailable()
        }
    }

    static func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw InkyduBackendClient.BackendUnavailable()
        }
    }
}

/// Do not forward bearer credentials or setup codes across redirects.
private final class BackendRedirectPolicy: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum InkyduBackendClient {
    nonisolated struct BackendUnavailable: Error {}
    static let shared = BackendSessionClient()

    nonisolated static func validBaseURL(_ value: String) -> URL? {
        guard let parts = URLComponents(string: value), parts.scheme == "https",
              let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil,
              parts.fragment == nil, parts.path.isEmpty || parts.path == "/" else { return nil }
        return parts.url
    }

    nonisolated static func validSignedURL(_ value: String) -> Bool {
        guard let parts = URLComponents(string: value) else { return false }
        return parts.scheme == "wss" && parts.host == "api.elevenlabs.io"
            && parts.user == nil && parts.password == nil
            && (parts.port == nil || parts.port == 443)
            && parts.path == "/v1/convai/conversation" && parts.fragment == nil
    }

    static func fetchSignedURL() async throws -> String {
        guard let connection = BackendCredentialStore.read() else { throw BackendUnavailable() }
        return try await shared.fetchSignedURL(connection: connection)
    }

    static func enroll(baseURL: String, code: String) async throws {
        guard let url = validBaseURL(baseURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw BackendUnavailable()
        }
        let connection = try await shared.enroll(baseURL: url,
            code: code.trimmingCharacters(in: .whitespacesAndNewlines))
        try BackendCredentialStore.save(connection)
    }

    nonisolated static func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration,
                                 delegate: BackendRedirectPolicy(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        return try await session.data(for: request)
    }
}

/// Access tokens live in memory for at most five minutes. The revocable device
/// credential is used only to obtain a session, never sent to ElevenLabs.
actor BackendSessionClient {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    private let transport: Transport
    private struct AccessSession: Sendable { let token: String; let expires: Date }
    private var sessions: [BackendCredentialStore.Connection: AccessSession] = [:]
    private var inFlight: [BackendCredentialStore.Connection: Task<AccessSession, Error>] = [:]

    init(transport: @escaping Transport = InkyduBackendClient.send) {
        self.transport = transport
    }

    func enroll(baseURL: URL, code: String) async throws -> BackendCredentialStore.Connection {
        struct Enrollment: Decodable { let device_id: String; let device_credential: String }
        let body = try JSONEncoder().encode(["code": code])
        let (data, response) = try await request(baseURL, path: "api/auth/enroll", method: "POST", body: body)
        guard response.statusCode == 200 else { throw InkyduBackendClient.BackendUnavailable() }
        let result = try JSONDecoder().decode(Enrollment.self, from: data)
        guard !result.device_id.isEmpty, result.device_credential.count >= 32 else {
            throw InkyduBackendClient.BackendUnavailable()
        }
        return .init(baseURL: baseURL, credential: result.device_credential, deviceID: result.device_id)
    }

    func fetchSignedURL(connection: BackendCredentialStore.Connection) async throws -> String {
        guard InkyduBackendClient.validBaseURL(connection.baseURL.absoluteString) != nil else {
            throw InkyduBackendClient.BackendUnavailable()
        }
        for attempt in 0...1 {
            let token = try await sessionToken(for: connection)
            let (data, response) = try await request(connection.baseURL,
                path: "api/elevenlabs/signed-url", method: "GET", token: token)
            if response.statusCode == 401 && attempt == 0 {
                if sessions[connection]?.token == token { sessions[connection] = nil }
                continue
            }
            guard response.statusCode == 200 else { throw InkyduBackendClient.BackendUnavailable() }
            struct SignedURL: Decodable { let signed_url: String }
            let result = try JSONDecoder().decode(SignedURL.self, from: data)
            guard InkyduBackendClient.validSignedURL(result.signed_url) else {
                throw InkyduBackendClient.BackendUnavailable()
            }
            return result.signed_url
        }
        throw InkyduBackendClient.BackendUnavailable()
    }

    private func sessionToken(for connection: BackendCredentialStore.Connection) async throws -> String {
        if let session = sessions[connection], session.expires > Date() { return session.token }
        if let task = inFlight[connection] { return try await task.value.token }
        let task = Task { try await self.issueSession(for: connection) }
        inFlight[connection] = task
        defer { inFlight[connection] = nil }
        let session = try await task.value
        sessions[connection] = session
        return session.token
    }

    private func issueSession(for connection: BackendCredentialStore.Connection) async throws -> AccessSession {
        struct Session: Decodable { let access_token: String; let expires_in: Int }
        let (data, response) = try await request(connection.baseURL, path: "api/auth/session",
                                               method: "POST", token: connection.credential)
        guard response.statusCode == 200 else { throw InkyduBackendClient.BackendUnavailable() }
        let session = try JSONDecoder().decode(Session.self, from: data)
        guard !session.access_token.isEmpty, (1...300).contains(session.expires_in) else {
            throw InkyduBackendClient.BackendUnavailable()
        }
        return AccessSession(token: session.access_token,
            expires: Date().addingTimeInterval(Double(max(0, session.expires_in - 15))))
    }

    private func request(_ baseURL: URL, path: String, method: String,
                         token: String? = nil, body: Data? = nil) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: baseURL.appendingPathComponent(path),
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpMethod = method
        request.httpBody = body
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await transport(request)
        guard let http = response as? HTTPURLResponse else { throw InkyduBackendClient.BackendUnavailable() }
        return (data, http)
    }
}
