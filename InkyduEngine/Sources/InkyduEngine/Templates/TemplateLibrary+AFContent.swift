/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `generalPraise`, `comfortPrompts`
/// arrays, and `responseCorrectAnswer`'s topic-specific switch (`"loud"`, `"carrots"/
/// "carrot"`, `"oinky"/"pig"`, `"friends"`). Intentionally partial over `StoryTopic` —
/// only these 4 topics have praise content, matching `responseCorrectAnswer`'s original
/// 4-case switch exactly. `MoveSelector` falls back to `.genericPraise` for every other topic.
extension TemplateLibrary {
    static func afContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .affirmationMove, context: .slot(.genericPraise)): [
                "Yes, that's right!",
                "You got it!",
                "Great job!",
                "Nice work!"
            ],
            TemplateKey(move: .affirmationMove, context: .slot(.comfort)): [
                "It's okay. We can figure it out together.",
                "You're safe with me. We can go slow.",
                "That's okay. I'm right here with you."
            ],
            TemplateKey(move: .affirmationMove, context: .topic(.loud)): [
                "Yes, they were loud!", "You got it!", "Yes, that's right!"
            ],
            TemplateKey(move: .affirmationMove, context: .topic(.carrots)): [
                "Yes, they pulled carrots!", "Nice work!", "You got it!"
            ],
            TemplateKey(move: .affirmationMove, context: .topic(.pig)): [
                "Yes, it was Oinky!", "Yes, that's right!", "Great job!"
            ],
            TemplateKey(move: .affirmationMove, context: .topic(.friends)): [
                "Yes, they became friends!", "You got it!", "Nice work!"
            ]
        ]
    }
}
