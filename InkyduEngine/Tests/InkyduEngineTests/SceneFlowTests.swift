import XCTest
@testable import InkyduEngine

final class SceneFlowTests: XCTestCase {
    private func question(choices: Bool = true, hunt: Bool = false) -> SceneFSM {
        var scene = SceneFSM(interaction: .gradedQuestion, hasChoices: choices, hasHunt: hunt)
        scene.reduce(.narrationFinished)
        scene.reduce(.speechFinished)
        return scene
    }

    func testCorrectAnswerCompletesCommentBeforeHuntAndAdvancesOnce() {
        var scene = SceneFSM(interaction: .gradedQuestion, hasChoices: true, hasHunt: true)
        XCTAssertEqual(scene.reduce(.start), [.speak(.narration)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.speak(.prompt)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.listenForComment])
        XCTAssertEqual(scene.reduce(.answerSubmitted), [.evaluateAnswer])
        XCTAssertEqual(scene.reduce(.replyReady(.correct)), [.speak(.reply)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(1.4)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.speak(.huntPrompt)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.listenForHunt])
        XCTAssertEqual(scene.reduce(.foundTarget), [.speak(.huntSuccess)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(1.4)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
        for event: SceneFSM.Event in [.timerExpired, .speechFinished, .foundTarget] {
            XCTAssertTrue(scene.reduce(event).isEmpty)
        }
    }

    func testWrongAnswersAreBoundedToTwoAttemptsThenReveal() {
        var scene = question()
        scene.reduce(.answerSubmitted)
        scene.reduce(.replyReady(.respond))
        XCTAssertEqual(scene.answerAttempts, 1)
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(0.7)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.listenForComment])
        scene.reduce(.answerSubmitted)
        scene.reduce(.replyReady(.respond))
        XCTAssertEqual(scene.answerAttempts, 2)
        XCTAssertEqual(scene.reduce(.speechFinished), [.speak(.reveal)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(1.4)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testSilenceRetriesOnceThenOffersChoicesAndCannotStall() {
        var scene = question()
        XCTAssertEqual(scene.reduce(.silence), [.speak(.patientRetry)])
        XCTAssertEqual(scene.silenceAttempts, 1)
        XCTAssertEqual(scene.reduce(.speechFinished), [.listenForComment])
        XCTAssertEqual(scene.reduce(.silence), [.speak(.unclear)])
        XCTAssertEqual(scene.silenceAttempts, 2)
        XCTAssertEqual(scene.reduce(.speechFinished), [.showChoices, .wait(15)])
        XCTAssertEqual(scene.phase, .choices)
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testChoiceUsesSameEvaluationAndResetsSilenceCount() {
        var scene = question()
        scene.reduce(.silence); scene.reduce(.speechFinished)
        scene.reduce(.silence); scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.answerSubmitted), [.evaluateAnswer])
        XCTAssertEqual(scene.silenceAttempts, 0)
        scene.reduce(.replyReady(.correct)); scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testObservationSilenceDoesNotRetryOrRevealAnAnswer() {
        var scene = SceneFSM(interaction: .observation, hasChoices: false, hasHunt: true)
        scene.reduce(.narrationFinished); scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.silence), [.wait(0.3)])
        XCTAssertEqual(scene.silenceAttempts, 0)
        XCTAssertEqual(scene.reduce(.timerExpired), [.speak(.huntPrompt)])
    }

    func testConnectionFailureIsNotTreatedAsChildSilence() {
        var scene = question()
        XCTAssertEqual(scene.reduce(.connectionFailed), [.speak(.connectionFailure)])
        XCTAssertEqual(scene.silenceAttempts, 0)
        XCTAssertEqual(scene.reduce(.speechFinished), [.showChoices, .wait(15)])
    }

    func testQuestionDetourPreservesAnswerBudgetAndReasksPrompt() {
        var scene = question()
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.respond))
        scene.reduce(.speechFinished); scene.reduce(.timerExpired)
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.detour))
        XCTAssertEqual(scene.reduce(.speechFinished), [.speak(.prompt)])
        XCTAssertEqual(scene.answerAttempts, 1)
    }

    func testRepeatedOffTopicRepliesCannotCreateAnEndlessPromptLoop() {
        var scene = question()
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.followUp))
        XCTAssertEqual(scene.reduce(.speechFinished), [.speak(.prompt)])
        scene.reduce(.speechFinished)
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.followUp))
        XCTAssertEqual(scene.clarificationAttempts, 2)
        XCTAssertEqual(scene.reduce(.speechFinished), [.showChoices, .wait(15)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testReplayAndExplicitFollowUpAreEngineActions() {
        var scene = question()
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.repeatPage))
        XCTAssertEqual(scene.reduce(.speechFinished), [.replayPage])
        scene = question()
        scene.reduce(.answerSubmitted); scene.reduce(.replyReady(.followUp))
        XCTAssertEqual(scene.reduce(.speechFinished), [.speak(.prompt)])
    }

    func testMissingChoicesStillHasBoundedSilenceAndConnectionRecovery() {
        var scene = question(choices: false)
        scene.reduce(.silence); scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.silence), [.speak(.reveal)])
        scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
        scene = question(choices: false)
        scene.reduce(.connectionFailed)
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(4)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testEveryContentConfigurationTerminatesOnTransportFailure() {
        for interaction: SceneFSM.Interaction in [.none, .observation, .openQuestion, .gradedQuestion] {
            for choices in [false, true] {
                for hunt in [false, true] {
                    var scene = SceneFSM(interaction: interaction, hasChoices: choices, hasHunt: hunt)
                    var effects = scene.reduce(.start)
                    var advances = 0, highlights = 0
                    for _ in 0..<24 {
                        guard advances == 0, !effects.isEmpty else { break }
                        var next: [SceneFSM.Effect] = []
                        for effect in effects {
                            switch effect {
                            case .speak(let speech):
                                if speech == .huntHint { highlights += 1 }
                                next += scene.reduce(.speechFailed)
                            case .listenForComment, .listenForHunt: next += scene.reduce(.connectionFailed)
                            case .wait: next += scene.reduce(.timerExpired)
                            case .advancePage: advances += 1
                            default: break
                            }
                        }
                        effects = next
                    }
                    XCTAssertEqual(advances, 1, "Unbounded flow for \(interaction), \(choices), \(hunt)")
                    XCTAssertLessThanOrEqual(highlights, 1)
                }
            }
        }
    }

    func testOldTokensCannotCompleteCurrentReplyOrAnotherReplayOfSamePage() {
        var scene = question()
        let listening = scene.token
        scene.reduce(.answerSubmitted, token: listening)
        let evaluating = scene.token
        scene.reduce(.replyReady(.correct), token: evaluating)
        XCTAssertTrue(scene.reduce(.silence, token: listening).isEmpty)
        XCTAssertTrue(scene.reduce(.replyReady(.respond), token: evaluating).isEmpty)
        XCTAssertEqual(scene.phase, .reply)
        let oldPage = scene.token
        scene = question()
        XCTAssertTrue(scene.reduce(.speechFinished, token: oldPage).isEmpty)
        XCTAssertEqual(scene.phase, .listening)
    }

    func testDuplicateAndOutOfOrderCompletionsDoNotConsumeCurrentToken() {
        var scene = SceneFSM(interaction: .none, hasChoices: false, hasHunt: false)
        let token = scene.token
        XCTAssertTrue(scene.reduce(.timerExpired).isEmpty)
        XCTAssertEqual(scene.token, token)
        scene.reduce(.narrationFinished)
        let waiting = scene.token
        XCTAssertTrue(scene.reduce(.speechFinished).isEmpty)
        XCTAssertEqual(scene.token, waiting)
        XCTAssertEqual(scene.reduce(.timerExpired, token: waiting), [.advancePage])
    }

    func testAskDuringNarrationPreservesCompletionButIdleAskRejectsOldTimer() {
        var scene = SceneFSM(interaction: .none, hasChoices: false, hasHunt: false)
        scene.reduce(.start)
        let narration = scene.token
        scene.reduce(.suspend(preservingSpeech: true))
        XCTAssertTrue(scene.reduce(.speechFinished, token: narration).isEmpty)
        XCTAssertEqual(scene.reduce(.resume(preservingSpeech: true)), [.monitorSpeech])
        XCTAssertEqual(scene.reduce(.speechFinished, token: narration), [.wait(3.2)])
        let waiting = scene.token
        scene.reduce(.suspend(preservingSpeech: false))
        XCTAssertTrue(scene.reduce(.timerExpired, token: waiting).isEmpty)
        XCTAssertEqual(scene.reduce(.resume(preservingSpeech: false)), [.wait(3.2)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testAskPreservesHintLevelAndCancellingItDoesNotReopenMic() {
        var scene = SceneFSM(interaction: .none, hasChoices: false, hasHunt: true)
        scene.reduce(.narrationFinished); scene.reduce(.speechFinished)
        scene.reduce(.silence); scene.reduce(.speechFinished)
        scene.reduce(.suspend(preservingSpeech: false))
        XCTAssertEqual(scene.reduce(.resume(preservingSpeech: false)), [.speak(.huntHint)])
        scene.reduce(.speechFinished)
        scene.reduce(.suspend(preservingSpeech: false))
        XCTAssertEqual(scene.reduce(.cancelQuestion), [.wait(3.2)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testMuteDuringNarrationDoesNotInvalidatePlaybackCompletion() {
        var scene = SceneFSM(interaction: .gradedQuestion, hasChoices: true, hasHunt: false)
        scene.reduce(.start)
        let token = scene.token
        scene.reduce(.muted)
        XCTAssertEqual(scene.token, token)
        XCTAssertEqual(scene.reduce(.speechFinished, token: token), [.wait(2.8)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testOfflineHuntUsesEngineTimerAndOnlyOneHighlightBeforeFallback() {
        var scene = SceneFSM(interaction: .none, hasChoices: false, hasHunt: true)
        scene.reduce(.narrationFinished); scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.inputUnavailable), [.wait(8)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.speak(.huntHint)])
        scene.reduce(.speechFinished)
        XCTAssertEqual(scene.reduce(.inputUnavailable), [.wait(8)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.speak(.huntContinue)])
        XCTAssertEqual(scene.reduce(.speechFinished), [.wait(8)])
        XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
    }

    func testTerminalSceneCannotBeReopenedByCancelledQuestion() {
        var scene = SceneFSM(interaction: .none, hasChoices: false, hasHunt: false)
        scene.reduce(.narrationFinished); scene.reduce(.timerExpired)
        XCTAssertEqual(scene.phase, .finished)
        XCTAssertTrue(scene.reduce(.cancelQuestion).isEmpty)
    }

    func testSafetyBypassesEveryReachableBeatIncludingSuspendedAndChoices() {
        let paths: [[SceneFSM.Event]] = [[], [.narrationFinished], [.narrationFinished, .speechFinished],
            [.requestListening, .answerSubmitted], [.requestListening, .silence],
            [.requestListening, .silence, .speechFinished, .silence, .speechFinished],
            [.commentFinished], [.commentFinished, .unsuccessfulAttempt],
            [.commentFinished, .unsuccessfulAttempt, .unsuccessfulAttempt],
            [.requestListening, .suspend(preservingSpeech: false)]]
        for path in paths {
            var scene = question(hunt: true)
            for event in path { scene.reduce(event) }
            XCTAssertEqual(scene.reduce(.replyReady(.safety)), [.speak(.reply)])
            XCTAssertEqual(scene.state, .safeProtocol)
            for event: SceneFSM.Event in [.foundTarget, .answerSubmitted, .replyReady(.correct), .requestListening,
                                           .continueTapped, .cancelQuestion, .unsuccessfulAttempt] {
                XCTAssertTrue(scene.reduce(event).isEmpty)
            }
            XCTAssertEqual(scene.reduce(.speechFinished), [.wait(1.4)])
            XCTAssertEqual(scene.reduce(.timerExpired), [.advancePage])
            XCTAssertEqual(scene.state, .safeProtocol)
        }
    }
}
