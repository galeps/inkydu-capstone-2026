/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `storyFinished` array.
extension TemplateLibrary {
    static func seContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .sessionEnd, context: .slot(.storyFinished)): [
                "The story is all done.",
                "We finished the story.",
                "That was the end of the book."
            ]
        ]
    }
}
