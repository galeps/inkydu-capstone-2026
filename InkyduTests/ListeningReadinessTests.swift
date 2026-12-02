import XCTest
@testable import Inkydu

/// Regression coverage for final-ux-stabilization items #2 and #3: the child must never
/// be invited to speak before the Agent confirms real readiness, and a transcript
/// arriving the instant the mic unmutes must never be lost.
@MainActor
final class ListeningReadinessTests: XCTestCase {
    func testListeningUIOnlyAppearsAfterAgentReady() async {
        let fake = FakeLiveConversationProvider()
        fake.autoFiresAgentReady = false
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 1.0) { fake.beginChildTurnCallCount > 0 }

        // Mic has been "unmuted" (beginChildTurn called) but the Agent hasn't
        // confirmed readiness yet — must not show the listening state.
        XCTAssertNotEqual(viewModel.childFacingState, .listening)

        fake.simulateAgentReady()
        await waitUntil(timeout: 1.0) { viewModel.childFacingState == .listening }
        XCTAssertEqual(viewModel.childFacingState, .listening)
    }

    // The actual regression test for the transcript race: a transcript sent at the
    // exact moment beginChildTurn() resolves (the worst case — as early as physically
    // possible) must still be captured, because the subscription is prepared before
    // beginChildTurn is ever called, not after.
    func testTranscriptObservationBeginsBeforeMicUnmute() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        fake.onBeginChildTurn = { [weak fake] in
            fake?.simulateUserTranscript("a cottage")
        }

        viewModel.beginListening(for: page)

        await waitUntil(timeout: 3.0) { viewModel.lastEngineDebugSnapshot != nil }
        XCTAssertNotNil(viewModel.lastEngineDebugSnapshot, "a transcript sent the instant the mic unmuted was lost")
    }
}
