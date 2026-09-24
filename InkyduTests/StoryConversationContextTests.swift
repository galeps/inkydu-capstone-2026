import XCTest
@testable import Inkydu

final class StoryConversationContextTests: XCTestCase {
    // Regression test for the real bug this fixed: approvedCharacters/vocabularyTerms
    // were always sent empty to the Agent regardless of what a story actually declared.
    func testFormattedContextIncludesCharactersAndVocabularyWhenProvided() {
        let context = StoryConversationContext(
            storyTitle: "Goldilocks and the Three Bears",
            storyID: "story2",
            pageNumber: 4,
            currentNarration: "Goldilocks tasted the porridge.",
            currentPrompt: "Which bowl was just right?",
            approvedCharacters: ["Goldilocks", "Baby Bear"],
            vocabularyTerms: ["porridge", "cottage"],
            expectedAnswer: "the small bowl",
            acceptedAliases: ["the little bowl"],
            interactionMode: .scheduledComprehension
        )

        let formatted = context.formattedForAgent

        XCTAssertTrue(formatted.contains("Goldilocks"))
        XCTAssertTrue(formatted.contains("Baby Bear"))
        XCTAssertTrue(formatted.contains("porridge"))
        XCTAssertTrue(formatted.contains("cottage"))
        XCTAssertTrue(formatted.contains("the small bowl"))
        XCTAssertTrue(formatted.contains("scheduled_comprehension"))
    }

    func testFormattedContextNeverIncludesEmptySections() {
        let context = StoryConversationContext(
            storyTitle: "Test Story",
            storyID: "story",
            pageNumber: 1,
            currentNarration: "Once upon a time.",
            currentPrompt: nil,
            approvedCharacters: [],
            vocabularyTerms: [],
            expectedAnswer: nil,
            acceptedAliases: [],
            interactionMode: .freeStoryQuestion
        )

        let formatted = context.formattedForAgent

        XCTAssertFalse(formatted.contains("Characters in this story:"))
        XCTAssertFalse(formatted.contains("Vocabulary terms"))
        XCTAssertFalse(formatted.contains("expected answer"))
    }
}

final class WordTimingDecodingTests: XCTestCase {
    func testDecodesRealAlignmentJSONShape() throws {
        let json = """
        [
            {"word": "Baby", "start": 1.24, "end": 1.55},
            {"word": "Bear", "start": 1.56, "end": 1.88}
        ]
        """.data(using: .utf8)!

        let timings = try JSONDecoder().decode([WordTiming].self, from: json)

        XCTAssertEqual(timings.count, 2)
        XCTAssertEqual(timings[0].word, "Baby")
        XCTAssertEqual(timings[0].start, 1.24)
        XCTAssertEqual(timings[1].word, "Bear")
    }
}
