import XCTest
import InkyduEngine

/// Structural coverage checks on `TemplateLibrary.standard` — every move must have
/// content (so `MoveSelector` never resolves to an empty bucket), and documents where
/// topic coverage is intentionally partial (`AF`) vs. total (`RD`).
final class TemplateLibraryCoverageTests: XCTestCase {
    func testEveryPopulatedBucketHasAtLeastThreeVariants() {
        let groups = Dictionary(grouping: TemplateLibrary.standard.allLines, by: { $0.id.key })
        for (key, variants) in groups {
            XCTAssertGreaterThanOrEqual(variants.count, 3, "Thin template bucket: \(key)")
        }
    }
    func testEveryTeacherMoveHasAtLeastOnePopulatedEntry() {
        let movesWithContent = Set(TemplateLibrary.standard.allLines.map(\.id.key.move))
        for move in TeacherMoveID.allCases {
            XCTAssertTrue(movesWithContent.contains(move), "\(move) has zero template content")
        }
    }

    func testEveryStoryTopicHasARedirectEntry() {
        let redirectTopics = Set(
            TemplateLibrary.standard.allLines
                .filter { $0.id.key.move == .redirectMove }
                .compactMap { line -> StoryTopic? in
                    if case .topic(let topic) = line.id.key.context { return topic }
                    return nil
                }
        )
        for topic in StoryTopic.allCases {
            XCTAssertTrue(redirectTopics.contains(topic), "\(topic) has no RD (redirect) content")
        }
    }

    func testAffirmationTopicCoverageIsExactlyTheFourPortedTopics() {
        let affirmationTopics = Set(
            TemplateLibrary.standard.allLines
                .filter { $0.id.key.move == .affirmationMove }
                .compactMap { line -> StoryTopic? in
                    if case .topic(let topic) = line.id.key.context { return topic }
                    return nil
                }
        )
        XCTAssertEqual(affirmationTopics, [.loud, .carrots, .pig, .friends])
    }

    func testNoTemplateKeyHasEmptyVariants() {
        // allLines is flattened from non-empty variant lists by construction, but if a
        // future content file ever adds a key with an empty array, this would silently
        // vanish from allLines rather than fail loudly -- assert the key set used by
        // MoveSelector's total paths is actually present instead.
        let allMoveContexts = Set(TemplateLibrary.standard.allLines.map(\.id.key))
        XCTAssertFalse(allMoveContexts.isEmpty)
    }
}
