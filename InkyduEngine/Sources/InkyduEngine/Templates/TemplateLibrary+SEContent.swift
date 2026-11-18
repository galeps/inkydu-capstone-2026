/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `storyFinished` array.
extension TemplateLibrary {
    static func seContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .sessionEnd, context: .slot(.endGuide)): [
                "Tap Read Again to hear this story, or Choose Another Story to find a new book.",
                "We can read this book again. Tap Read Again, or Choose Another Story for a new one.",
                "Would you like another story? Tap Choose Another Story, or Read Again for this book."
            ],
            TemplateKey(move: .sessionEnd, context: .slot(.storyFinished)): [
                "The story is all done.",
                "We finished the story.",
                "That was the end of the book."
            ]
        ]
    }
}
