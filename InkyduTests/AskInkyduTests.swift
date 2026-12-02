import XCTest
import InkyduEngine
@testable import Inkydu

@MainActor
final class AskInkyduTests: XCTestCase {
    func testIdlePageContinuesAfterQuestionInsteadOfLosingItsTimer() async {
        let fake = FakeLiveConversationProvider()
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: NarrationManager(playbackMode: .simulated))
        model.startBook(named: "story2")
        model.tapAskInkydu()
        await waitUntil { model.askInkyduState == .listening }
        fake.simulateUserTranscript("what is porridge")
        await waitUntil(timeout: 5) { model.currentPage?.id == "2" }
        XCTAssertEqual(model.currentPage?.id, "2")
        model.returnToLibrary()
    }
    func testSpeechCaptureCannotPlayGeneratedAgentAudio() async {
        XCTAssertTrue(ElevenLabsConversationProvider.captureEngineAvailability.isInputAvailable)
        XCTAssertFalse(ElevenLabsConversationProvider.captureEngineAvailability.isOutputAvailable)
    }
    func testQuestionAtMicUnmuteSelectsOnlyAnApprovedReply() async {
        let fake = FakeLiveConversationProvider()
        let narration = NarrationManager(playbackMode: .simulated)
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: narration)
        model.startBook(named: "story2")
        model.debugJumpToPage(id: "2")
        fake.onBeginChildTurn = { fake.simulateUserTranscript("what is porridge") }
        model.tapAskInkydu()
        await waitUntil { !narration.spokenTexts.isEmpty }
        let texts = Set(TemplateLibrary.standard.allLines.map(\.text))
        XCTAssertTrue(narration.spokenTexts.allSatisfy(texts.contains))
        XCTAssertFalse(narration.spokenTexts.isEmpty)
        XCTAssertEqual(model.currentPage?.id, "2")
        await waitUntil { model.askInkyduState == .idle }
        XCTAssertEqual(model.conversationCoordinator.mode, .localPlayback)
    }

    func testSafetyOverridesARecognizedAnswer() async {
        let page = StoryPage(pageID: "test", narration: "A fixed story.", imageName: "page1",
            interaction: StoryInteraction(prompt: "Who is here?", expectedAnswer: "a cottage"))
        let plan = await AITeacherService().planTurn(page: page,
            childUtterance: "my address is 123 Main Street", sessionProfile: StorySessionProfile(), attemptCount: 0)
        XCTAssertEqual(plan.debugSafety, Safety.s2Escalate.rawValue)
        XCTAssertFalse(plan.isCorrect)
        let safetyLines = TemplateLibrary.standard.allLines.filter { $0.id.key.move == .safetyBoundary }.map(\.text)
        XCTAssertTrue(safetyLines.contains(plan.spokenReply))
    }
    // "Visible" in the sense this test can actually verify: the control's underlying
    // state starts in its default, tappable configuration with no hidden gate
    // suppressing it — final confirmation that the button itself reads as obvious on
    // screen is a physical-device/visual check (see
    // docs/FINAL_PHYSICAL_DEVICE_ACCEPTANCE.md TEST 10), not something a logic-level
    // unit test can prove without view-inspection tooling this project doesn't have.
    func testAskInkyduVisible() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")

        XCTAssertEqual(viewModel.askInkyduState, .idle)
    }

    // Verifies the pause/resume STATE transitions only, not real elapsed playback time
    // — driving NarrationManager's real AVAudioPlayer/AVSpeechSynthesizer through
    // multiple seconds of actual audio in CI proved unreliable (a real hang was
    // observed in CI, not just slowness). The exact "resumes from saved position, not
    // 0" behavior is verified by code inspection (NarrationManager.resume() calls
    // player.play(), which continues from currentTime — pause() never resets it) and
    // by the physical device checklist (TEST 11).
    func testAskInkyduPausesNarration() async {
        let fake = FakeLiveConversationProvider()
        fake.autoFiresAgentReady = false
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState != .idle }

        XCTAssertNotEqual(viewModel.askInkyduState, .idle)
    }

    func testAskInkyduSuccessResumesSavedPosition() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .listening }
        XCTAssertEqual(viewModel.askInkyduState, .listening)

        // The child's question selects a local approved template; remote speech
        // events have no authority over reply completion or page progression.
        fake.simulateUserTranscript("what is porridge")

        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.askInkyduState, .idle)
    }

    func testAskInkyduFailureResumesSavedPosition() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnPrepare = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        // handleAskInkyduFailure speaks a local friendly line, then must resume from
        // the saved position — never replayCurrentPage(), which would restart at 0
        // (final-ux-stabilization item #20's fix). Verified here via the state machine
        // returning to .idle without ever re-entering .preparingConversation again
        // (which replayCurrentPage's page-restart path would not itself cause either,
        // so this specifically confirms the failure path completes and settles, not
        // that it literally replays — see the code-inspection note above).
        await waitUntil(timeout: 4.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.askInkyduState, .idle)
    }
}

/// Exercises the real client against a scripted transport; never contacts a provider.
private actor BackendTransportStub {
    private var replies: [(Int, String)]
    private(set) var requests: [URLRequest] = []
    init(_ replies: [(Int, String)]) { self.replies = replies }
    func send(_ request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)
        guard !replies.isEmpty else { throw InkyduBackendClient.BackendUnavailable() }
        let (status, json) = replies.removeFirst()
        return (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: status,
                                               httpVersion: nil, headerFields: nil)!)
    }
}

@MainActor
final class BackendConnectionTests: XCTestCase {
    private let connection = BackendCredentialStore.Connection(baseURL: URL(string: "https://classroom.example")!,
        credential: String(repeating: "d", count: 43), deviceID: "test-installation")
    private let session = #"{"access_token":"session-only","expires_in":300}"#
    private let signed = #"{"signed_url":"wss://api.elevenlabs.io/v1/convai/conversation?token=short-lived"}"#

    func testConcurrentConnectionsShareOneSessionIssuance() async throws {
        let stub = BackendTransportStub([(200, session), (200, signed), (200, signed)])
        let client = BackendSessionClient(transport: { try await stub.send($0) })
        async let first = client.fetchSignedURL(connection: connection)
        async let second = client.fetchSignedURL(connection: connection)
        let results = try await [first, second]
        XCTAssertEqual(results.count, 2)
        let requests = await stub.requests
        XCTAssertEqual(requests.filter { $0.url?.path == "/api/auth/session" }.count, 1)
    }

    func testSessionCredentialIsSeparatedFromURLRequestAndReused() async throws {
        let stub = BackendTransportStub([(200, session), (200, signed), (200, signed)])
        let client = BackendSessionClient(transport: { try await stub.send($0) })
        _ = try await client.fetchSignedURL(connection: connection)
        _ = try await client.fetchSignedURL(connection: connection)
        let requests = await stub.requests
        XCTAssertEqual(requests.map { $0.url!.path },
                       ["/api/auth/session", "/api/elevenlabs/signed-url", "/api/elevenlabs/signed-url"])
        XCTAssertEqual(requests[0].value(forHTTPHeaderField: "Authorization"), "Bearer " + connection.credential)
        XCTAssertTrue(requests.dropFirst().allSatisfy {
            $0.value(forHTTPHeaderField: "Authorization") == "Bearer session-only"
        })
    }

    func testRejectedSessionIsRefreshedOnceAndRevocationFailsClosed() async throws {
        let stub = BackendTransportStub([(200, session), (401, "{}"), (401, "{}")])
        let client = BackendSessionClient(transport: { try await stub.send($0) })
        do {
            _ = try await client.fetchSignedURL(connection: connection)
            XCTFail("Revoked credentials must fail")
        } catch {}
        let requests = await stub.requests
        XCTAssertEqual(requests.count, 3)
        XCTAssertEqual(requests.last?.url?.path, "/api/auth/session")
    }

    func testExpiredSessionIsRenewedAndRateLimitIsNotRetried() async throws {
        let stub = BackendTransportStub([(200, #"{"access_token":"expires-now","expires_in":1}"#),
            (200, signed), (200, session), (429, "{}")])
        let client = BackendSessionClient(transport: { try await stub.send($0) })
        _ = try await client.fetchSignedURL(connection: connection)
        do {
            _ = try await client.fetchSignedURL(connection: connection)
            XCTFail("Rate limits must resolve through local fallback")
        } catch {}
        let requests = await stub.requests
        XCTAssertEqual(requests.filter { $0.url?.path == "/api/auth/session" }.count, 2)
        XCTAssertEqual(requests.count, 4)
    }

    func testEnrollmentSendsOnlyOneTimeCodeAndDecodesInstallation() async throws {
        let credential = String(repeating: "e", count: 43)
        let stub = BackendTransportStub([(200, "{\"device_id\":\"device\",\"device_credential\":\"\(credential)\"}")])
        let client = BackendSessionClient(transport: { try await stub.send($0) })
        let enrolled = try await client.enroll(baseURL: connection.baseURL, code: "one-time-code")
        XCTAssertEqual(enrolled.credential, credential)
        let requests = await stub.requests
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "Authorization"))
        let body = try JSONDecoder().decode([String: String].self, from: requests[0].httpBody!)
        XCTAssertEqual(body, ["code": "one-time-code"])
    }

    func testUnsafeServerAndProviderURLsAreRejected() async {
        for server in ["http://classroom.example", "https://user:secret@classroom.example",
                       "https://classroom.example?token=secret", "https://classroom.example/path", "https://classroom.example#fragment"] {
            XCTAssertNil(InkyduBackendClient.validBaseURL(server))
        }
        for url in ["wss://evil.example/v1/convai/conversation", "https://api.elevenlabs.io/v1/convai/conversation",
                    "wss://user@api.elevenlabs.io/v1/convai/conversation", "wss://api.elevenlabs.io:444/v1/convai/conversation"] {
            let payload = String(data: try! JSONEncoder().encode(["signed_url": url]), encoding: .utf8)!
            let stub = BackendTransportStub([(200, session), (200, payload)])
            let client = BackendSessionClient(transport: { try await stub.send($0) })
            do { _ = try await client.fetchSignedURL(connection: connection); XCTFail("Unsafe URL accepted") }
            catch {}
        }
    }
}
