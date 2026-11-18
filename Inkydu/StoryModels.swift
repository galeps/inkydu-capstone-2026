import InkyduEngine

typealias StoryDocument = StoryContentDocument
typealias StoryPage = StoryContentPage
typealias StoryInteraction = StoryContentInteraction

enum StoryInteractionFactory {
    static func resolvedInteraction(for page: StoryPage) -> StoryInteraction? {
        if let interaction = page.interaction { return interaction }
        guard let comment = page.comment else { return nil }
        return StoryInteraction(prompt: InkyduEngine().line(for: comment.templateKey).text,
                                allowFreeResponse: true)
    }
}
