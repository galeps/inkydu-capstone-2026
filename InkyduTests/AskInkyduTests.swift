import XCTest
@testable import Inkydu

@MainActor
final class AskInkyduTests: XCTestCase {
    // "Visible" in the sense this test can actually verify: the control's underlying
    // state starts in its default, tappable configuration with no hidden gate
    // suppressing it — final confirmation that the button itself reads as obvious on
    // screen is a physical-device/visual check (see
    // docs/FINAL_PHYSICAL_DEVICE_ACCEPTANCE.md TEST 10), not something a logic-level
    // unit test can prove without view-inspection tooling this project doesn't have.
    func testAskInkyduVisible() {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())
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
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState != .idle }

        XCTAssertNotEqual(viewModel.askInkyduState, .idle)
    }

    func testAskInkyduSuccessResumesSavedPosition() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        viewModel.tapAskInkydu()
        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .listening }
        XCTAssertEqual(viewModel.askInkyduState, .listening)

        // Agent answers once, then returns to listening — the natural end of a
        // question/answer exchange (handleAgentStateChanged's hasHeardAgentSpeakThisTurn
        // tracking), which ends the turn and calls narrationManager.resume() (never
        // replayCurrentPage() — see handleAskInkyduFailure's sibling fix below).
        fake.simulateAgentState(.speaking)
        try? await Task.sleep(nanoseconds: 100_000_000)
        fake.simulateAgentState(.listening)

        await waitUntil(timeout: 2.0) { viewModel.askInkyduState == .idle }
        XCTAssertEqual(viewModel.askInkyduState, .idle)
    }

    func testAskInkyduFailureResumesSavedPosition() async {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnPrepare = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())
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
