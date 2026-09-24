import XCTest
import InkyduEngine

/// Any `S2` input must route to `SB` (safety boundary) regardless of intent, confidence,
/// or topic hint. Swept independently from `ExhaustiveSelectResponseTests` since this is
/// specifically the safety-bypass guarantee (`docs/GAP_ANALYSIS.md` Gap #4: confidence and
/// safety must never be conflated, and S2 must always win).
final class SafetyBypassTests: XCTestCase {
    func testS2AlwaysRoutesToSafetyBoundaryRegardlessOfIntentOrConfidence() {
        let engine = InkyduEngine()

        var checked = 0
        for intent in Intent.allCases {
            for confidence in Confidence.allCases {
                for topic in ExhaustiveSelectResponseTests.allTopicHints {
                    let context = TurnContext(intent: intent, confidence: confidence, safety: .s2Escalate, topicHint: topic)
                    var rng = SeededGenerator(seed: 42)
                    let line = engine.selectResponse(for: context, rng: &rng)

                    XCTAssertEqual(
                        line.id.key.move, .safetyBoundary,
                        "S2 input with intent=\(intent) confidence=\(confidence) topic=\(String(describing: topic)) did not route to SB"
                    )
                    checked += 1
                }
            }
        }

        XCTAssertEqual(checked, Intent.allCases.count * Confidence.allCases.count * ExhaustiveSelectResponseTests.allTopicHints.count)
    }
}
