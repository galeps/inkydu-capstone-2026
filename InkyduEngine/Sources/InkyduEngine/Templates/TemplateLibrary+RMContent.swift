/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `readyToRead`, `libraryPrompts`,
/// `bookUnavailable`, `replayReplies`, `nextPageReplies` arrays.
extension TemplateLibrary {
    static func rmContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .readingMove, context: .slot(.launchGuide)): [
                "Tap My Library to choose a story with me.",
                "Let's find a book. Tap My Library.",
                "Your stories are in My Library. Tap it to begin."
            ],
            TemplateKey(move: .readingMove, context: .slot(.readyToRead)): [
                "Tap Let's Go and I will read with you.",
                "Tap Let's Go and I will start the story.",
                "Tap Let's Go and I will read us the book."
            ],
            TemplateKey(move: .readingMove, context: .slot(.libraryPrompt)): [
                "Pick a book and I will read with you.",
                "Choose a book and I will read it out loud.",
                "Pick a story and I will read with you."
            ],
            TemplateKey(move: .readingMove, context: .slot(.bookUnavailable)): [
                "I couldn't open that book yet.",
                "That book is not ready yet.",
                "I need a moment before I can open that book."
            ],
            TemplateKey(move: .readingMove, context: .slot(.replayRequest)): [
                "Okay, we can hear it again.",
                "Sure, let's hear it again.",
                "Okay, I can read it again."
            ],
            TemplateKey(move: .readingMove, context: .slot(.nextPage)): [
                "Okay, let's see the next page.",
                "Let's turn the page.",
                "Okay, here comes the next page."
            ]
        ]
    }
}
