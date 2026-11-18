import XCTest
@testable import Inkydu

@MainActor
final class AudioConversationCoordinatorTests: XCTestCase {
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

    func testEnterLiveConversationTransitionsToElevenLabsMode() async throws {
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: FakeLiveConversationProvider(),
            audioHardware: FakeAudioHardwareController()
        )

        try await coordinator.enterLiveConversation(context: sampleContext())

        XCTAssertEqual(coordinator.mode, .elevenLabsConversation)
    }

    func testEnterLocalPlaybackEndsAnyActiveConversation() async throws {
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: FakeAudioHardwareController()
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        await coordinator.enterLocalPlayback()

        XCTAssertEqual(coordinator.mode, .localPlayback)
        XCTAssertEqual(provider.endSessionCallCount, 1)
    }

    // The core invariant this type exists to enforce: LOCAL_PLAYBACK and
    // ELEVENLABS_CONVERSATION are never both active. Verified here by checking that
    // ending a conversation actually leaves conversation mode, not by inspecting
    // AVAudioSession state directly (not observable from a unit test).
    func testModeIsNeverBothLocalAndLiveSimultaneously() async throws {
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: FakeAudioHardwareController()
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        XCTAssertEqual(coordinator.mode, .elevenLabsConversation)

        await coordinator.enterLocalPlayback()
        XCTAssertNotEqual(coordinator.mode, .elevenLabsConversation)
        XCTAssertEqual(coordinator.mode, .localPlayback)
    }

    func testFailedPrepareNeverEntersConversationMode() async {
        let provider = FakeLiveConversationProvider()
        provider.shouldThrowOnPrepare = true
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: FakeAudioHardwareController()
        )

        do {
            try await coordinator.enterLiveConversation(context: sampleContext())
            XCTFail("expected enterLiveConversation to throw")
        } catch {
            // expected — a connection failure must never silently claim to have
            // entered live conversation mode.
        }

        XCTAssertNotEqual(coordinator.mode, .elevenLabsConversation)
    }

    func testEnterIdleEndsAnyActiveConversation() async throws {
        let provider = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: provider,
            audioHardware: FakeAudioHardwareController()
        )

        try await coordinator.enterLiveConversation(context: sampleContext())
        await coordinator.enterIdle()

        XCTAssertEqual(coordinator.mode, .idle)
        XCTAssertEqual(provider.endSessionCallCount, 1)
    }
}
