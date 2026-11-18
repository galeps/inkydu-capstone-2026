import InkyduEngine
import XCTest
@testable import Inkydu

/// Regression coverage for final-ux-stabilization item #1: an ordinary page (no
/// `interaction`) must never open the microphone or speak a hands-free invitation.
@MainActor
final class NonInteractionPageTests: XCTestCase {
    private func assertHuntCompletes(on pageID: String) async {
        let fake = FakeLiveConversationProvider()
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: NarrationManager(playbackMode: .simulated))
        model.startBook(named: "story")
        model.debugJumpToPage(id: pageID)
        let page = model.currentPage!
        model.afterNarrationFinished(for: page)
        model.selectFallbackChoice(page.interaction?.expectedAnswer ?? "I see bunnies")
        await waitUntil(timeout: 4) { model.huntTarget != nil }
        guard let target = model.huntTarget else {
            XCTFail("Hunt did not follow comment on page \(pageID)")
            model.returnToLibrary()
            return
        }
        model.tapHunt(x: target.x, y: target.y)
        await waitUntil(timeout: 4) { model.currentPage?.id != pageID || model.appStage == .end }
        XCTAssertTrue(model.currentPage?.id != pageID || model.appStage == .end)
        model.returnToLibrary()
    }

    func testVerifiedHuntOnPage4Completes() async { await assertHuntCompletes(on: "4") }
    func testVerifiedHuntOnPage5Completes() async { await assertHuntCompletes(on: "5") }
    func testVerifiedHuntOnPage6Completes() async { await assertHuntCompletes(on: "6") }
    func testVerifiedHuntOnPage7Completes() async { await assertHuntCompletes(on: "7") }
    func testVerifiedHuntOnPage8Completes() async { await assertHuntCompletes(on: "8") }
    func testVerifiedHuntOnPage9Completes() async { await assertHuntCompletes(on: "9") }
    func testVerifiedHuntOnPage12Completes() async { await assertHuntCompletes(on: "12") }

    func testSilentCommentLeadsToOneHintThenFallbackAndAutomaticContinuation() async {
        let fake = FakeLiveConversationProvider()
        let narration = NarrationManager(playbackMode: .simulated)
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: narration)
        model.startBook(named: "story")
        model.debugJumpToPage(id: "4")
        model.afterNarrationFinished(for: model.currentPage!)
        await waitUntil(timeout: 4) { model.isHuntHintVisible }
        XCTAssertTrue(model.isHuntHintVisible)
        await waitUntil(timeout: 3) { model.isHuntFallback }
        XCTAssertTrue(model.isHuntFallback)
        let hints = Set(TemplateLibrary.standard.allLines.filter {
            $0.id.key == TemplateKey(move: .clarifyMove, context: .slot(.huntHint))
        }.map(\.text))
        XCTAssertEqual(narration.spokenTexts.filter(hints.contains).count, 1)
        await waitUntil(timeout: 10) { model.currentPage?.id == "5" }
        XCTAssertEqual(model.currentPage?.id, "5")
        model.returnToLibrary()
    }

    func testHuntPromptSurvivesPauseAndNavigationCancelsOldCompletions() async {
        let fake = FakeLiveConversationProvider()
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: NarrationManager(playbackMode: .simulated))
        model.startBook(named: "story")
        model.debugJumpToPage(id: "4")
        model.afterNarrationFinished(for: model.currentPage!)
        model.selectFallbackChoice("I see bunnies")
        await waitUntil(timeout: 4) { model.huntTarget != nil }
        model.togglePausePlay()
        XCTAssertTrue(model.narrationManager.isPaused)
        XCTAssertNotNil(model.huntTarget)
        model.togglePausePlay()
        await waitUntil { fake.beginChildTurnCallCount > 0 }
        XCTAssertGreaterThan(fake.beginChildTurnCallCount, 0)
        model.moveToNextPage()
        XCTAssertNil(model.huntTarget)
        await waitUntil(timeout: 2) { model.currentPage?.id == "5" }
        XCTAssertFalse(model.isHuntHintVisible)
        model.returnToLibrary()
    }

    func testSafetyDuringCommentSkipsHunt() async {
        let fake = FakeLiveConversationProvider()
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: NarrationManager(playbackMode: .simulated))
        model.startBook(named: "story")
        model.debugJumpToPage(id: "4")
        model.afterNarrationFinished(for: model.currentPage!)
        model.selectFallbackChoice("my address is 123 Main Street")
        await waitUntil(timeout: 4) { model.currentPage?.id == "5" }
        XCTAssertEqual(model.currentPage?.id, "5")
        XCTAssertNil(model.huntTarget)
        model.returnToLibrary()
    }

    func testVerifiedHuntTargetFollowsCommentAndTapContinues() async {
        let fake = FakeLiveConversationProvider()
        let narration = NarrationManager(playbackMode: .simulated)
        let model = StoryExperienceViewModel(liveConversationProvider: fake,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: narration)
        model.startBook(named: "story")
        model.debugJumpToPage(id: "9")
        model.afterNarrationFinished(for: model.currentPage!)
        model.selectFallbackChoice("Oinky")
        await waitUntil(timeout: 4) { model.huntTarget != nil }
        XCTAssertNotNil(model.huntTarget)
        guard let target = model.huntTarget else { return }
        model.tapHunt(x: target.x, y: target.y)
        await waitUntil(timeout: 4) { model.currentPage?.id == "10" }
        XCTAssertEqual(model.currentPage?.id, "10")
    }
    func testNonInteractionPageNeverStartsListening() async {
        let fake = FakeLiveConversationProvider()
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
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
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))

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

@MainActor
final class SceneFlowIntegrationTests: XCTestCase {
    private func model(_ provider: FakeLiveConversationProvider,
                       policy: ChildTurnPolicy? = nil) -> StoryExperienceViewModel {
        StoryExperienceViewModel(liveConversationProvider: provider, childTurnPolicy: policy ?? .forTesting,
            audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
    }

    func testEngineTracksWrongAnswerAndCorrectChoiceCompletesSameBeat() async {
        let provider = FakeLiveConversationProvider()
        let model = model(provider)
        model.startBook(named: "story2"); model.debugJumpToPage(id: "2")
        model.selectFallbackChoice("a river")
        await waitUntil { model.controller.scene.answerAttempts == 1 }
        XCTAssertEqual(model.controller.scene.answerAttempts, 1)
        model.selectFallbackChoice("a cottage")
        await waitUntil { model.currentPage?.id == "3" }
        XCTAssertEqual(model.currentPage?.id, "3")
        XCTAssertEqual(model.controller.scene.answerAttempts, 0)
        model.returnToLibrary()
    }

    func testCancelledEvaluationCannotSpeakAfterReturningToLibrary() async {
        let provider = FakeLiveConversationProvider()
        let model = model(provider)
        model.startBook(named: "story2"); model.debugJumpToPage(id: "2")
        model.selectFallbackChoice("a cottage")
        model.returnToLibrary()
        await waitUntil(timeout: 0.3) { !model.narrationManager.spokenTexts.isEmpty }
        XCTAssertEqual(model.appStage, .library)
        XCTAssertTrue(model.narrationManager.spokenTexts.isEmpty)
        XCTAssertEqual(provider.prepareCallCount, 0)
    }

    func testAskSafetyResponseBypassesPendingCommentAndHunt() async {
        let provider = FakeLiveConversationProvider()
        let model = model(provider)
        model.startBook(named: "story"); model.debugJumpToPage(id: "4")
        model.tapAskInkydu()
        await waitUntil { model.askInkyduState == .listening }
        provider.simulateUserTranscript("my address is 123 Main Street")
        await waitUntil(timeout: 4) { model.currentPage?.id == "5" }
        XCTAssertEqual(model.currentPage?.id, "5")
        XCTAssertNil(model.huntTarget)
        let boundaries = Set(TemplateLibrary.standard.allLines.filter {
            $0.id.key.move == .safetyBoundary
        }.map(\.text))
        XCTAssertTrue(model.narrationManager.spokenTexts.contains(where: boundaries.contains))
        model.returnToLibrary()
    }

    func testSlowReadinessDoesNotSpendTheChildsSilenceBudget() async {
        let provider = FakeLiveConversationProvider()
        provider.autoFiresAgentReady = false
        let model = model(provider, policy: ChildTurnPolicy(
            initialSpeechWaitSafetyCeiling: 0.2, agentReadySafetyCeiling: 2))
        model.startBook(named: "story2"); model.debugJumpToPage(id: "2")
        model.beginListening(for: model.currentPage!)
        await waitUntil { provider.beginChildTurnCallCount == 1 }
        try? await Task.sleep(nanoseconds: 350_000_000)
        provider.simulateAgentReady()
        try? await Task.sleep(nanoseconds: 100_000_000)
        provider.simulateUserTranscript("a cottage")
        await waitUntil(timeout: 4) { model.currentPage?.id == "3" }
        XCTAssertEqual(model.currentPage?.id, "3")
        XCTAssertEqual(provider.beginChildTurnCallCount, 1)
        model.returnToLibrary()
    }

    func testMutedNarrationStillContinuesWithoutOpeningMicrophone() async {
        let provider = FakeLiveConversationProvider()
        let model = model(provider)
        model.startBook(named: "story2")
        model.beginStoryPlayback()
        await waitUntil { model.narrationManager.isSpeaking }
        model.toggleMicrophoneMuted()
        await waitUntil(timeout: 5) { model.currentPage?.id == "2" }
        XCTAssertEqual(model.currentPage?.id, "2")
        XCTAssertEqual(provider.beginChildTurnCallCount, 0)
        model.returnToLibrary()
    }
}

@MainActor
final class SceneSafetyInterruptionTests: XCTestCase {
    func testUnsafeAskDoesNotResumeTheInterruptedNarration() async {
        let provider = FakeLiveConversationProvider()
        let narration = NarrationManager(playbackMode: .simulated)
        let model = StoryExperienceViewModel(liveConversationProvider: provider,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: narration)
        model.startBook(named: "story"); model.debugJumpToPage(id: "4")
        model.beginStoryPlayback()
        await waitUntil { narration.isSpeaking }
        model.tapAskInkydu()
        await waitUntil { model.askInkyduState == .listening }
        provider.simulateUserTranscript("my address is 123 Main Street")
        await waitUntil { model.controller.scene.state == .safeProtocol && model.controller.scene.phase == .waiting }
        XCTAssertEqual(model.controller.scene.state, .safeProtocol)
        XCTAssertEqual(model.controller.scene.phase, .waiting)
        XCTAssertFalse(narration.isSpeaking, "Safety must not restore the interrupted scene audio")
        XCTAssertNil(model.huntTarget)
        model.returnToLibrary()
    }
}

@MainActor
final class SceneReplayCancellationTests: XCTestCase {
    func testOldAskCancellationCannotSkipReplayOfTheSamePage() async {
        let provider = FakeLiveConversationProvider()
        let model = StoryExperienceViewModel(liveConversationProvider: provider,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: NarrationManager(playbackMode: .simulated))
        model.startBook(named: "story2"); model.debugJumpToPage(id: "2")
        model.tapAskInkydu()
        await waitUntil { model.askInkyduState == .listening }
        model.endAskInkyduConversation()
        model.replayCurrentPage()
        await waitUntil(timeout: 2) { model.controller.scene.phase == .listening }
        XCTAssertEqual(model.currentPage?.id, "2")
        XCTAssertEqual(model.controller.scene.phase, .listening,
                       "Old cancellation must not replace the replay's question with an advance timer")
        model.returnToLibrary()
    }
}
