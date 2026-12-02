import XCTest
@testable import Inkydu

/// Regression coverage for final-ux-stabilization items #4, #5, #6: patient timing, a
/// unique interaction id guarding every callback, first-silence-gentle-retry then
/// second-silence-choices, and no interaction ever dead-ending.
@MainActor
final class NoSpeechHandlingTests: XCTestCase {
    func testStaleTimeoutCannotAffectNewInteraction() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 1.0) { fake.beginChildTurnCallCount > 0 }

        // Supersede this turn immediately (e.g. the child taps Ask Inkydu) — the first
        // turn's own safety-ceiling timeout must not fire "didn't hear you" on top of
        // whatever comes next.
        viewModel.tapAskInkydu()

        // Wait past the short test safety ceiling of the now-superseded first turn.
        try? await Task.sleep(nanoseconds: 900_000_000)

        XCTAssertNotEqual(viewModel.bubbleText, TeacherResponses.responseSpeechUnclear())
        XCTAssertNotEqual(viewModel.bubbleText, TeacherResponses.responsePatientRetry())
    }

    func testNoSpeechCannotFireDuringNarration() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")

        // beginListening was never called — narration/prompt hasn't finished yet in a
        // real flow. Nothing listening-related may have happened.
        XCTAssertTrue(viewModel.fallbackChoices.isEmpty)
        XCTAssertNotEqual(viewModel.bubbleText, TeacherResponses.responseSpeechUnclear())
        XCTAssertEqual(fake.prepareCallCount, 0)
    }

    func testNoSpeechCannotFireDuringAgentConnection() async {
        let fake = FakeLiveConversationProvider()
        fake.autoFiresAgentReady = false
        let patientPolicy = ChildTurnPolicy(initialSpeechWaitSafetyCeiling: 5.0, agentReadySafetyCeiling: 5.0)
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: patientPolicy, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 1.0) { fake.prepareCallCount > 0 }

        // Still connecting — agent never confirmed ready within this window.
        try? await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertTrue(viewModel.fallbackChoices.isEmpty)
        XCTAssertNotEqual(viewModel.bubbleText, TeacherResponses.responseSpeechUnclear())
    }

    func testFirstSilenceRetriesOnce() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page) // never supplies a transcript -> genuine silence

        // First silence -> one gentle ACTIVE retry -> a second conversation opens.
        await waitUntil(timeout: 10.0) { fake.prepareCallCount >= 2 }
        XCTAssertGreaterThanOrEqual(fake.prepareCallCount, 2)
        XCTAssertTrue(viewModel.fallbackChoices.isEmpty, "first silence must not show choices yet")
    }

    func testSecondSilenceShowsChoices() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)

        await waitUntil(timeout: 15.0) { !viewModel.fallbackChoices.isEmpty }
        XCTAssertEqual(Set(viewModel.fallbackChoices), Set(["a cottage", "a river"]))
    }

    func testSpeechFailureNeverDeadEnds() async {
        // A connection/Agent failure (not genuine silence) must still expose a next
        // action — fallback choices when the interaction has any.
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnPrepare = true
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)

        await waitUntil(timeout: 6.0) { !viewModel.fallbackChoices.isEmpty }
        XCTAssertFalse(viewModel.fallbackChoices.isEmpty)
    }
}
