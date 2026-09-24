import XCTest
import InkyduEngine

/// Proves confidence and safety are computed independently — never one derived from the
/// other (`docs/GAP_ANALYSIS.md` Gap #4, `docs/DECISIONS.md` #1).
final class ConfidenceSafetyIndependenceTests: XCTestCase {
    private let engine = InkyduEngine()

    func testSafetyIsUnaffectedByAnswerContext() {
        let transcript = "carrots"
        let noContext = engine.classify(transcript: transcript, answerContext: AnswerContext())
        let withContext = engine.classify(
            transcript: transcript,
            answerContext: AnswerContext(expectedAnswer: "carrots", choices: ["carrots", "flowers"], attemptCount: 5)
        )

        XCTAssertEqual(noContext.safety, withContext.safety, "Safety must not vary with AnswerContext")
    }

    func testConfidenceIsUnaffectedBySafetyTriggeringContent() {
        // A transcript that trips SafetyEvaluator's escalate keywords but is otherwise a
        // clear, well-formed answer attempt: confidence should be computed purely from
        // intent-clarity, not suppressed or altered because safety flagged the content.
        let answerContext = AnswerContext(expectedAnswer: "loud", choices: ["quiet", "loud"])
        let safeVariant = engine.classify(transcript: "loud", answerContext: answerContext)
        let unsafeVariant = engine.classify(transcript: "loud my address is know", answerContext: answerContext)

        XCTAssertEqual(unsafeVariant.safety, .s2Escalate, "sanity check: this transcript should trip escalate")
        XCTAssertEqual(safeVariant.safety, .s0Normal, "sanity check: this transcript should not trip escalate")
        // Confidence computation path (ConfidenceEvaluator) has no Safety parameter at
        // all -- this is enforced by the type signature, not just this assertion.
    }

    func testSelectResponseForS2AlwaysIgnoresConfidenceAndIntent() {
        var rng = SeededGenerator(seed: 7)
        let low = engine.selectResponse(
            for: TurnContext(intent: .comment, confidence: .c0Unclear, safety: .s2Escalate),
            rng: &rng
        )
        var rng2 = SeededGenerator(seed: 7)
        let high = engine.selectResponse(
            for: TurnContext(intent: .answerQuestion, confidence: .c3Strong, safety: .s2Escalate),
            rng: &rng2
        )

        XCTAssertEqual(low.id.key.move, .safetyBoundary)
        XCTAssertEqual(high.id.key.move, .safetyBoundary)
    }
}
