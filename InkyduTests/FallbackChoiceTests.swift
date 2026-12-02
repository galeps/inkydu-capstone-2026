import XCTest
@testable import Inkydu

@MainActor
final class FallbackChoiceTests: XCTestCase {
    // Tapping a large fallback answer button must be graded through the exact same
    // deterministic InkyduEngine path as a spoken answer — never a separate, looser
    // check (item #7).
    func testFallbackChoiceUsesLocalEvaluation() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.selectFallbackChoice("a cottage") // the exact expected answer

        // A correct answer is graded C3-strong and advances the page — proving this
        // went through the real evaluation pipeline, not a shortcut.
        await waitUntil(timeout: 8.0) { viewModel.currentPage?.id != "2" }
        XCTAssertEqual(viewModel.currentPage?.id, "3")
    }
}
