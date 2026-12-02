import XCTest
@testable import Inkydu

@MainActor
final class AudioModeAndOfflineTests: XCTestCase {
    // LOCAL_PLAYBACK and ELEVENLABS_CONVERSATION must never both be the active audio
    // mode at once (AudioConversationCoordinator's core invariant).
    func testAudioModesMutuallyExclusive() async throws {
        let fake = FakeLiveConversationProvider()
        let coordinator = AudioConversationCoordinator(
            narrationManager: NarrationManager(playbackMode: .simulated),
            liveConversationProvider: fake,
            audioHardware: FakeAudioHardwareController()
        )

        let context = StoryConversationContext(
            storyTitle: "Test Story", storyID: "story2", pageNumber: 2,
            currentNarration: "Once upon a time.", currentPrompt: nil,
            approvedCharacters: [], vocabularyTerms: [],
            expectedAnswer: nil, acceptedAliases: [],
            interactionMode: .scheduledComprehension
        )

        try await coordinator.enterLiveConversation(context: context)
        XCTAssertEqual(coordinator.mode, .elevenLabsConversation)

        await coordinator.enterLocalPlayback()
        XCTAssertEqual(coordinator.mode, .localPlayback)
        XCTAssertNotEqual(coordinator.mode, .elevenLabsConversation)
    }

    // Ask Inkydu failing (network down, or any other connection failure — offline is
    // one instance of the same underlying case) must leave the child on the same page,
    // not bounce them anywhere (final-ux-stabilization item #23/#20).
    func testOfflineFallbackDoesNotRestartPage() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnPrepare = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let pageID = viewModel.currentPage!.id

        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.currentPage?.id, pageID)
    }
}
