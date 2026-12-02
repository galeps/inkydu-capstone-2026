import Foundation
import InkyduEngine

/// Builds the "story so far" text sent to the ElevenLabs Agent: narration from page 1
/// through the current page ONLY, never anything after it (final-ask-inkydu-flow
/// #11/#12). This is what lets the Agent correctly answer "why did Goldilocks eat the
/// porridge?" on page 4 (already revealed) while refusing to spoil something from page
/// 9 the child hasn't reached yet — even though the underlying LLM may already "know"
/// the story from its own training. The system prompt is what actually enforces the
/// no-spoiler rule; this builder's only job is to never hand it the future in the first
/// place.
enum StorySoFarContextBuilder {
    static func build(pages: [StoryPage], upToIndex currentIndex: Int) -> String {
        guard !pages.isEmpty, currentIndex >= 0 else { return "" }

        let revealedPages = pages.prefix(currentIndex + 1)
        return revealedPages.enumerated()
            .map { index, page in "Page \(index + 1): \(page.narration)" }
            .joined(separator: "\n")
    }
}
