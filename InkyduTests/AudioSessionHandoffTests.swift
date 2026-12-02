import XCTest
@testable import Inkydu

// Deterministic, mock-only coverage for the physical-iPad audio-session/microphone
// handoff bug (final-ask-inkydu-flow "-3001" fix) — no real AVAudioSession, no real
// LiveKit/ElevenLabs network connection, no real microphone. Each test targets one
// specific invariant the fix relies on, using `FakeLiveConversationProvider` to
// simulate the exact conditions that were previously impossible to reproduce
// deterministically (slow connects, mic-unmute failures, superseded attempts).
@MainActor
final class AudioSessionHandoffTests: XCTestCase {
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

    // Item 3 of the fix spec: AudioConversationCoordinator must already be in
    // .elevenLabsConversation mode before any microphone-unmute attempt — never after.
    func testAudioOwnerSwitchesBeforeMicUnmute() async throws {
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: FakeAudioHardwareController()
        )
        var modeAtUnmuteTime: AudioConversationMode?
        provider.onBeginChildTurn = { modeAtUnmuteTime = coordinator.mode }

        try await coordinator.enterLiveConversation(context: sampleContext())
        try await provider.beginChildTurn()

        XCTAssertEqual(modeAtUnmuteTime, .elevenLabsConversation)
    }

    // NarrationManager must never reassert its own .playback audio session while
    // ElevenLabs/LiveKit owns audio — verified observably via narration staying
    // paused for the full duration of a live conversation, not just at the moment it
    // starts.
    func testNarrationDoesNotReassertPlaybackDuringElevenLabs() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.narrationManager.speak(viewModel.currentPage!.narration)
        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .listening }
        XCTAssertEqual(viewModel.askInkyduState, .listening)
        XCTAssertTrue(viewModel.narrationManager.isPaused)

        fake.simulateAgentState(.speaking)
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(viewModel.narrationManager.isPaused, "narration must stay paused while the Agent is speaking")
        XCTAssertFalse(viewModel.narrationManager.isPlaying)

        // End the turn cleanly so this test doesn't leave the Agent-speaking mouth
        // toggle loop running past the test's own lifetime (a real cause of CI hangs
        // in this suite previously).
        viewModel.endAskInkyduConversation()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .idle }
    }

    // The microphone must not be unmuted before the conversation is genuinely
    // prepared — simulated here with an artificially slow `prepare()` so the test can
    // observe the in-between state deterministically instead of racing real network
    // timing.
    func testMicUnmuteWaitsForActiveConversation() async {
        let fake = FakeLiveConversationProvider()
        fake.prepareDelayNanoseconds = 300_000_000
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(fake.beginChildTurnCallCount, 0, "must not attempt to unmute before prepare() resolves")

        await waitUntil(timeout: 2.0) { fake.beginChildTurnCallCount == 1 }
        XCTAssertEqual(fake.beginChildTurnCallCount, 1)
    }

    // A mic-unmute failure (the exact physically-observed -3001 shape: transport
    // connects fine, but toggling the microphone fails) must end the conversation
    // rather than leaving it dangling half-connected.
    func testFailedMicUnmuteEndsConversation() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnBeginChildTurn = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { fake.endSessionCallCount == 1 }
        XCTAssertEqual(fake.endSessionCallCount, 1)
    }

    // ...and must hand audio ownership back to local playback, never leaving the
    // coordinator claiming a conversation that no longer exists.
    func testFailedMicUnmuteRestoresLocalPlayback() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnBeginChildTurn = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { viewModel.conversationCoordinator.mode == .localPlayback }
        XCTAssertEqual(viewModel.conversationCoordinator.mode, .localPlayback)
    }

    // ...and must reset Ask Inkydu's own state machine back to idle — never stuck in
    // .preparingConversation/.listening/.agentSpeaking after a failure.
    func testFailedMicUnmuteResetsAgentState() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnBeginChildTurn = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.askInkyduState, .idle)
        XCTAssertFalse(viewModel.isAgentMouthOpen)
    }

    // The session-generation-ID guard: an Ask Inkydu attempt that gets superseded
    // (child backs out mid-connect) while `enterLiveConversation()` is still in
    // flight must not, on finally resolving, silently reclaim conversation mode after
    // teardown already completed. This is the concrete "stale async callback
    // corrupts state" scenario the fix guards against.
    func testStaleAgentStateCannotUpdateNewSession() async {
        let fake = FakeLiveConversationProvider()
        fake.prepareDelayNanoseconds = 400_000_000
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 1.0) { viewModel.askInkyduState == .preparingConversation }
        XCTAssertEqual(viewModel.askInkyduState, .preparingConversation)

        // The child (or the app) ends the turn while the connection attempt is still
        // in flight.
        viewModel.endAskInkyduConversation()
        await waitUntil(timeout: 1.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.conversationCoordinator.mode, .localPlayback)

        // Now let the stale attempt's prepare() actually resolve.
        try? await Task.sleep(nanoseconds: 700_000_000)

        XCTAssertEqual(viewModel.askInkyduState, .idle, "a stale connection attempt must not resurrect Ask Inkydu state")
        XCTAssertNotEqual(
            viewModel.conversationCoordinator.mode,
            .elevenLabsConversation,
            "a stale attempt's late success must not silently reclaim conversation mode after teardown"
        )
    }

    // The full happy path: a successful conversation must hand audio ownership all
    // the way back to local narration, not just settle askInkyduState to .idle.
    func testSuccessfulConversationRestoresNarrationAudio() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.narrationManager.speak(viewModel.currentPage!.narration)
        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .listening }
        XCTAssertTrue(viewModel.narrationManager.isPaused)

        fake.simulateUserTranscript("what is porridge")

        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.conversationCoordinator.mode, .localPlayback)
        XCTAssertFalse(viewModel.narrationManager.isPaused)
    }
}
