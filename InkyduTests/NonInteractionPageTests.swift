import XCTest
@testable import Inkydu

/// Regression coverage for final-ux-stabilization item #1: an ordinary page (no
/// `interaction`) must never open the microphone or speak a hands-free invitation.
@MainActor
final class NonInteractionPageTests: XCTestCase {
    func testNonInteractionPageNeverStartsListening() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())
        viewModel.startBook(named: "story2")

        let page = viewModel.currentPage!
        XCTAssertNil(StoryInteractionFactory.resolvedInteraction(for: page), "page 1 must have no interaction for this test to be meaningful")

        viewModel.afterNarrationFinished(for: page)
        try? await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertEqual(fake.prepareCallCount, 0, "an ordinary page must never open a live conversation")
        XCTAssertEqual(fake.beginChildTurnCallCount, 0)
    }

    func testHandsFreePromptIsNotAutomaticallySpoken() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController())

        var observedBubbleTexts: [String] = []
        let cancellable = viewModel.$bubbleText.sink { observedBubbleTexts.append($0) }

        viewModel.startBook(named: "story2")
        let page = viewModel.currentPage!
        viewModel.afterNarrationFinished(for: page)
        try? await Task.sleep(nanoseconds: 300_000_000)
        cancellable.cancel()

        // These are the exact lines from TemplateLibrary+CLContent.swift's
        // handsFreePrompt slot — physically observed firing automatically after
        // ordinary pages before this fix.
        let handsFreeLines: Set<String> = [
            "You can talk any time.",
            "I can listen if you want to talk.",
            "You can jump in and talk to me.",
            "I am ready if you want to say something."
        ]

        XCTAssertTrue(
            observedBubbleTexts.allSatisfy { !handsFreeLines.contains($0) },
            "bubbleText took a hands-free prompt value: \(observedBubbleTexts)"
        )
    }
}
