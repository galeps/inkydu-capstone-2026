import XCTest
import InkyduEngine

/// Any `S1` (caution) input must route to a gentle redirect regardless of intent or
/// confidence — distinct from `S2`'s full safety-boundary refusal. Mirrors
/// `SafetyBypassTests`'s structure for the S2 case. Before this fix, `MoveSelector` never
/// branched on `.s1Caution` at all, so caution-flagged input fell straight through to
/// normal intent-based selection, identical to `.s0Normal` — this test is what would have
/// failed under that bug.
final class CautionRedirectTests: XCTestCase {
    func testS1AlwaysRoutesToCautionRedirectRegardlessOfIntentOrConfidence() {
        let engine = InkyduEngine()

        var checked = 0
        for intent in Intent.allCases {
            for confidence in Confidence.allCases {
                for topic in ExhaustiveSelectResponseTests.allTopicHints {
                    let context = TurnContext(intent: intent, confidence: confidence, safety: .s1Caution, topicHint: topic)
                    var rng = SeededGenerator(seed: 13)
                    let line = engine.selectResponse(for: context, rng: &rng)

                    XCTAssertEqual(
                        line.id.key.move, .redirectMove,
                        "S1 input with intent=\(intent) confidence=\(confidence) topic=\(String(describing: topic)) did not route to a redirect"
                    )
                    checked += 1
                }
            }
        }

        XCTAssertEqual(checked, Intent.allCases.count * Confidence.allCases.count * ExhaustiveSelectResponseTests.allTopicHints.count)
    }

    func testS1IsDistinctFromS2() {
        let engine = InkyduEngine()
        let context = TurnContext(intent: .comment, confidence: .c1Weak, safety: .s1Caution)
        var rng = SeededGenerator(seed: 5)
        let line = engine.selectResponse(for: context, rng: &rng)

        XCTAssertNotEqual(line.id.key.move, .safetyBoundary, "S1 must not escalate to the S2 safety-boundary refusal")
    }
}
