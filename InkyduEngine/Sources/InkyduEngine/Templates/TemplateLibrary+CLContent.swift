/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `listeningPrompts`,
/// `handsFreePrompts`, `thinkingPrompts`, `mutedPrompts`, `speechUnclear`, `retryPrefixes`
/// arrays.
extension TemplateLibrary {
    static func clContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .clarifyMove, context: .slot(.listeningPrompt)): [
                "I'm listening.",
                "Go ahead. I'm listening.",
                "Tell me what you think.",
                "I can hear you now."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.handsFreePrompt)): [
                "You can talk any time.",
                "I can listen if you want to talk.",
                "You can jump in and talk to me.",
                "I am ready if you want to say something."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.thinking)): [
                "Let me think.",
                "I'm thinking.",
                "Let me figure it out."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.muted)): [
                "Listening is off right now.",
                "My listening ears are off right now.",
                "The microphone is off right now."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.speechUnclear)): [
                "I didn't quite hear that.",
                "Could you say that again?",
                "That was a little hard to hear.",
                "Can you try that one more time?"
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.patientRetry)): [
                "Take your time. I'm listening!",
                "No rush, I'm still here.",
                "Take a moment, then tell me.",
                "Whenever you're ready, I'm listening."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.connectionTrouble)): [
                "I'm having a little trouble listening right now.",
                "My listening ears are having a little trouble right now.",
                "Hmm, that didn't quite connect. Let's keep going.",
                "I'm having trouble hearing right now, but let's keep reading together!"
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.incorrectAnswerPrefix)): [
                "Nice try.",
                "Good try.",
                "You are close.",
                "That was a good guess."
            ]
        ]
    }
}
