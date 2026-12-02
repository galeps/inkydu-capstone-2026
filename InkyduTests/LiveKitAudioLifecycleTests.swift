import AVFoundation
import XCTest
@testable import Inkydu

// Deterministic, mock-only coverage for the definitive-livekit-audio fix — manual
// AVAudioSession/LiveKit-engine lifecycle ownership, replacing reliance on
// LiveKit's automatic configuration after physical iPad testing showed it did not
// reliably win the handoff race (`AUIOClient_StartIO failed (561145187)` / `!rec`,
// surfacing through LiveKit as "Audio Engine Error... -3001"). No test here touches
// real `AVAudioSession` or LiveKit's real audio engine — `FakeAudioHardwareController`
// stands in for both, per the fix spec's "No physical AVAudioEngine test is
// required in GitHub CI."
@MainActor
final class LiveKitAudioLifecycleTests: XCTestCase {
    private func sampleContext(mode: StoryConversationContext.InteractionMode = .scheduledComprehension) -> StoryConversationContext {
        StoryConversationContext(
            storyTitle: "Test Story",
            storyID: "story",
            pageNumber: 1,
            currentNarration: "Once upon a time.",
            currentPrompt: nil,
            approvedCharacters: [],
            vocabularyTerms: [],
            expectedAnswer: nil,
            acceptedAliases: [],
            interactionMode: mode
        )
    }

    func testConversationCategorySetBeforeStart() async throws {
        let hardware = FakeAudioHardwareController()
        let provider = FakeLiveConversationProvider()
        var orderAtPrepareStart: [String] = []
        provider.onPrepare = { orderAtPrepareStart = hardware.callOrder }
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())

        XCTAssertTrue(orderAtPrepareStart.contains("configureForRecording"), "session must be configured for recording before the conversation starts")
    }

    func testPlayAndRecordActiveBeforeMicEnable() async throws {
        let hardware = FakeAudioHardwareController()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: FakeLiveConversationProvider(),
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())

        XCTAssertNoThrow(try coordinator.assertReadyForMicrophoneUnmute())
    }

    func testMicCannotEnableWhilePlaybackCategory() async {
        let hardware = FakeAudioHardwareController()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: FakeLiveConversationProvider(),
            audioHardware: hardware
        )

        XCTAssertThrowsError(try coordinator.assertReadyForMicrophoneUnmute()) { error in
            XCTAssertTrue(error is AudioHandoffError)
        }
    }

    func testNarrationCannotReclaimSessionDuringConversation() async {
        let hardware = FakeAudioHardwareController()
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: hardware, narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .listening }

        XCTAssertEqual(viewModel.conversationCoordinator.mode, .elevenLabsConversation)
        XCTAssertFalse(
            viewModel.narrationManager.isOwnedByLocalPlayback(),
            "NarrationManager must not be able to reconfigure AVAudioSession while a live conversation owns audio"
        )
    }

    func testAudioOnlySmokeTestLifecycle() async {
        let hardware = FakeAudioHardwareController()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: FakeLiveConversationProvider(),
            audioHardware: hardware
        )

        let lines = await coordinator.runAudioInputSmokeTest()

        XCTAssertTrue(lines.contains { $0.contains("PASS") && $0.contains("LiveKit engine running") })
        XCTAssertTrue(hardware.callOrder.contains("startLocalRecording"))
        XCTAssertTrue(hardware.callOrder.contains("stopLocalRecording"))
        XCTAssertEqual(hardware.callOrder.last, "configureForPlayback", "must always restore playback configuration, even on success")
        XCTAssertFalse(hardware.isEngineRunning, "engine must be confirmed stopped by the end of the smoke test")
    }

    func testFirstConversationCleanup() async throws {
        let hardware = FakeAudioHardwareController()
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        await coordinator.enterLocalPlayback()

        XCTAssertEqual(coordinator.mode, .localPlayback)
        XCTAssertEqual(provider.endSessionCallCount, 1)
        XCTAssertTrue(hardware.callOrder.contains("setRecordingAlwaysPreparedMode(false)"), "prewarmed recording must be disabled on teardown")
    }

    func testSecondConversationStartsClean() async throws {
        let hardware = FakeAudioHardwareController()
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        await coordinator.enterLocalPlayback()
        try await coordinator.enterLiveConversation(context: sampleContext())

        XCTAssertEqual(coordinator.mode, .elevenLabsConversation)
        XCTAssertEqual(provider.prepareCallCount, 2)
        XCTAssertEqual(hardware.callOrder.filter { $0 == "configureForRecording" }.count, 2, "the second attempt must reconfigure recording itself, not assume leftover state")
    }

    func testFailedMicPublishEndsConversation() async {
        let hardware = FakeAudioHardwareController()
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnBeginChildTurn = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: hardware, narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { fake.endSessionCallCount == 1 }
        XCTAssertEqual(fake.endSessionCallCount, 1)
    }

    func testFailedMicPublishDisablesRecordingPreparedMode() async {
        let hardware = FakeAudioHardwareController()
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnBeginChildTurn = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: hardware, narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { hardware.callOrder.contains("setRecordingAlwaysPreparedMode(false)") }
        XCTAssertTrue(hardware.callOrder.contains("setRecordingAlwaysPreparedMode(false)"))
    }

    func testConversationEndsBeforePlaybackCategoryRestored() async throws {
        let hardware = FakeAudioHardwareController()
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        await coordinator.enterLocalPlayback()

        let prewarmDisabledIndex = hardware.callOrder.firstIndex(of: "setRecordingAlwaysPreparedMode(false)")
        let playbackRestoredIndex = hardware.callOrder.lastIndex(of: "configureForPlayback")
        XCTAssertNotNil(prewarmDisabledIndex)
        XCTAssertNotNil(playbackRestoredIndex)
        if let prewarmDisabledIndex, let playbackRestoredIndex {
            XCTAssertLessThan(prewarmDisabledIndex, playbackRestoredIndex, "must fully tear down the conversation before reconfiguring for playback")
        }
    }

    func testStaleConversationCannotReconfigureAudioSession() async {
        let hardware = FakeAudioHardwareController()
        let fake = FakeLiveConversationProvider()
        fake.prepareDelayNanoseconds = 400_000_000
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: hardware, narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 1.0) { viewModel.askInkyduState == .preparingConversation }

        viewModel.endAskInkyduConversation()
        await waitUntil(timeout: 1.0) { viewModel.askInkyduState == .idle }

        // Let the stale, superseded attempt's prepare() actually resolve.
        try? await Task.sleep(nanoseconds: 700_000_000)

        XCTAssertNotEqual(
            viewModel.conversationCoordinator.mode,
            .elevenLabsConversation,
            "a stale attempt's late success must not silently reclaim the audio session after teardown"
        )
    }

    func testRouteChangeDoesNotCorruptOwner() async throws {
        let hardware = FakeAudioHardwareController()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: FakeLiveConversationProvider(),
            audioHardware: hardware
        )

        try await coordinator.enterLiveConversation(context: sampleContext())

        NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: nil)
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(coordinator.mode, .elevenLabsConversation, "a route change must never itself flip audio ownership")
    }

    // Not one of the 12 named lifecycle tests, but directly verifies the FourCC
    // decoder used throughout the debug overlay against the exact physically
    // observed code, plus the non-printable and zero cases.
    func testFourCCDecodesKnownPhysicalFailureCode() async {
        XCTAssertEqual(AudioSessionDiagnostics.fourCC(561145187), "!rec")
        XCTAssertEqual(AudioSessionDiagnostics.fourCC(-3001), "")
        XCTAssertEqual(AudioSessionDiagnostics.fourCC(0), "")
    }
}
