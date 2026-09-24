import Foundation

/// Fetches a short-lived ElevenLabs signed URL from Inkydu's own backend
/// (see backend/main.py) — the permanent ELEVENLABS_API_KEY never ships inside this app.
///
/// The backend's base URL is intentionally not hardcoded: it comes from the
/// INKYDU_BACKEND_BASE_URL environment variable, set per-developer in the local Xcode
/// scheme (Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables),
/// which Xcode stores under xcuserdata/ — already gitignored, never committed. This
/// keeps a developer's personal backend URL (a local tunnel, a staging host, etc.) out
/// of source control the same way the API key itself is kept out of the client.
enum InkyduBackendClient {
    struct BackendUnavailable: Error {}

    static func fetchSignedURL() async throws -> String {
        guard let baseURLString = ProcessInfo.processInfo.environment["INKYDU_BACKEND_BASE_URL"],
              let baseURL = URL(string: baseURLString) else {
            throw BackendUnavailable()
        }

        let endpoint = baseURL.appendingPathComponent("api/elevenlabs/signed-url")

        let (data, response) = try await URLSession.shared.data(from: endpoint)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw BackendUnavailable()
        }

        struct SignedURLResponse: Decodable {
            let signedURL: String

            enum CodingKeys: String, CodingKey {
                case signedURL = "signed_url"
            }
        }

        let decoded = try JSONDecoder().decode(SignedURLResponse.self, from: data)
        return decoded.signedURL
    }
}
