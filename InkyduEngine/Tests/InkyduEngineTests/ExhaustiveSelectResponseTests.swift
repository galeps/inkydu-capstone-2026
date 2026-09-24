import XCTest
import InkyduEngine

/// Exhaustive sweep over every `(Intent, Confidence, Safety, StoryTopic?)` combination —
/// 8 x 4 x 3 x 12 = 1,152 tuples, checked in full, not sampled. Proves `selectResponse`
/// always returns a `TemplateLibrary` member: the whole point of invariant 1.
final class ExhaustiveSelectResponseTests: XCTestCase {
    func testEverySelectResponseResultIsAnApprovedLibraryMember() {
        let engine = InkyduEngine()
        let approvedIDs = Set(TemplateLibrary.standard.allLines.map(\.id))
        XCTAssertFalse(approvedIDs.isEmpty, "TemplateLibrary must not be empty")

        var checked = 0
        for intent in Intent.allCases {
            for confidence in Confidence.allCases {
                for safety in Safety.allCases {
                    for topic in Self.allTopicHints {
                        let context = TurnContext(intent: intent, confidence: confidence, safety: safety, topicHint: topic)
                        var rng = SeededGenerator(seed: 1)
                        let line = engine.selectResponse(for: context, rng: &rng)

                        XCTAssertTrue(
                            approvedIDs.contains(line.id),
                            "selectResponse(for: \(context)) returned a line not present in TemplateLibrary.standard"
                        )
                        checked += 1
                    }
                }
            }
        }

        XCTAssertEqual(checked, Intent.allCases.count * Confidence.allCases.count * Safety.allCases.count * Self.allTopicHints.count)
    }

    static let allTopicHints: [StoryTopic?] = [nil] + StoryTopic.allCases.map { $0 }
}
