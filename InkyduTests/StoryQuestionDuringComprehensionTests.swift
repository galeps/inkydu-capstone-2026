import XCTest
@testable import Inkydu

/// Regression coverage for final-ux-stabilization item #10: a genuine story-related
/// question asked mid-quiz gets a live Agent answer without losing or answering the
/// pending comprehension question itself — local InkyduEngine remains authoritative.
@MainActor
final class StoryQuestionDuringComprehensionTests: XCTestCase {
    func testStoryQuestionDuringComprehensionPreservesPendingQuestion() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 2.0) { fake.beginChildTurnCallCount > 0 }

        // "what ..." classifies as askQuestion (IntentClassifier.isQuestionIntent)
        // before it's ever compared against the expected answer — a real story
        // question, not an answer attempt.
        fake.simulateUserTranscript("what is porridge")

        // Simulate the Agent answering it live over the same connection.
        try? await Task.sleep(nanoseconds: 300_000_000)
        fake.simulateAgentState(.speaking)
        try? await Task.sleep(nanoseconds: 150_000_000)
        fake.simulateAgentState(.listening)

        // Must re-arm listening on the SAME page for the SAME pending question — never
        // advance, never mark an attempt, never show choices from this detour.
        await waitUntil(timeout: 5.0) { fake.beginChildTurnCallCount > 1 }
        XCTAssertEqual(viewModel.currentPage?.id, "2", "must never advance the page from a mid-quiz question detour")
        XCTAssertTrue(viewModel.fallbackChoices.isEmpty)
    }

    // The Agent answering a mid-quiz question must never itself be treated as
    // authoritative over page progression — only the local engine grading the actual
    // pending question can advance.
    func testAgentCannotAdvanceStory() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 2.0) { fake.beginChildTurnCallCount > 0 }
        fake.simulateUserTranscript("what is porridge")

        try? await Task.sleep(nanoseconds: 300_000_000)
        fake.simulateAgentState(.speaking)
        try? await Task.sleep(nanoseconds: 150_000_000)
        fake.simulateAgentState(.listening)

        // Give the whole detour + re-prompt time to settle.
        try? await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(viewModel.currentPage?.id, "2")
    }
}
