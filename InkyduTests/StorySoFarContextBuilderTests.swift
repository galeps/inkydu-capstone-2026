import InkyduEngine
import XCTest
@testable import Inkydu

/// Regression coverage for final-ask-inkydu-flow #11/#12: the Agent must know
/// everything the child has already heard (page 1 through the current page), and must
/// never receive anything from pages after it — no future-event spoilers, even though
/// the underlying LLM may already "know" a classic story from its own training.
final class StorySoFarContextBuilderTests: XCTestCase {
    private func samplePages() -> [StoryPage] {
        [
            StoryPage(pageID: "1", narration: "Once upon a time, Goldilocks walked into the woods."),
            StoryPage(pageID: "2", narration: "She found a cottage and knocked, but no one answered."),
            StoryPage(pageID: "3", narration: "Inside, she tasted three bowls of porridge."),
            StoryPage(pageID: "4", narration: "The three bears came home and found the broken chair."),
            StoryPage(pageID: "5", narration: "Goldilocks woke up and ran out of the cottage.")
        ]
    }

    func testStorySoFarContainsCurrentPage() {
        let storySoFar = StorySoFarContextBuilder.build(pages: samplePages(), upToIndex: 2)
        XCTAssertTrue(storySoFar.contains("tasted three bowls of porridge"))
    }

    func testStorySoFarContainsEarlierPages() {
        let storySoFar = StorySoFarContextBuilder.build(pages: samplePages(), upToIndex: 2)
        XCTAssertTrue(storySoFar.contains("walked into the woods"))
        XCTAssertTrue(storySoFar.contains("found a cottage"))
    }

    func testStorySoFarExcludesFuturePages() {
        let storySoFar = StorySoFarContextBuilder.build(pages: samplePages(), upToIndex: 2)
        XCTAssertFalse(storySoFar.contains("broken chair"))
        XCTAssertFalse(storySoFar.contains("ran out of the cottage"))
    }

    func testFuturePageContentNotIncluded() {
        // On the very first page, nothing from any later page should leak in.
        let storySoFar = StorySoFarContextBuilder.build(pages: samplePages(), upToIndex: 0)
        XCTAssertFalse(storySoFar.contains("porridge"))
        XCTAssertFalse(storySoFar.contains("broken chair"))
        XCTAssertTrue(storySoFar.contains("walked into the woods"))
    }

    // Proxy for "an earlier-page question can be answered": the formatted context the
    // Agent actually receives contains both the STORY SO FAR block and the no-spoiler
    // instruction, and an earlier page's fact is present in it — real end-to-end
    // "the Agent answers correctly" behavior needs a live Agent and is covered by
    // docs/FINAL_DEMO_PHYSICAL_TEST.md TEST 6, not a unit test.
    func testEarlierPageQuestionCanBeAnswered() {
        let storySoFar = StorySoFarContextBuilder.build(pages: samplePages(), upToIndex: 3)
        let context = StoryConversationContext(
            storyTitle: "Goldilocks and the Three Bears",
            storyID: "story2",
            pageNumber: 4,
            currentNarration: samplePages()[3].narration,
            currentPrompt: nil,
            approvedCharacters: ["Goldilocks", "Baby Bear"],
            vocabularyTerms: ["porridge", "cottage"],
            expectedAnswer: nil,
            acceptedAliases: [],
            interactionMode: .freeStoryQuestion,
            storySoFar: storySoFar
        )

        let formatted = context.formattedForAgent

        XCTAssertTrue(formatted.contains("STORY SO FAR"))
        XCTAssertTrue(formatted.contains("tasted three bowls of porridge"), "an earlier page's fact must be present")
        XCTAssertTrue(formatted.contains("haven't gotten there yet") || formatted.contains("Never reveal or hint"))
    }

    func testEmptyPagesProducesEmptyStorySoFar() {
        XCTAssertEqual(StorySoFarContextBuilder.build(pages: [], upToIndex: 0), "")
    }
}
