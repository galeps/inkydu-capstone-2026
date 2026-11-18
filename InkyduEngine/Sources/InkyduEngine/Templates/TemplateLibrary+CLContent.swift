/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `listeningPrompts`,
/// `handsFreePrompts`, `thinkingPrompts`, `mutedPrompts`, `speechUnclear`, `retryPrefixes`
/// arrays.
extension TemplateLibrary {
    static func clContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .clarifyMove, context: .slot(.connectionGuide)): [
                "A grown-up can help connect me. You can still listen to stories without a connection.",
                "Ask a grown-up to help with this page. Our stories can still play offline.",
                "This page is for your grown-up. We can read our stories without setting it up."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.huntPrompt)): [
                "Can you spot Oinky the pig?", "Where is Oinky hiding?", "Let's find Oinky in the picture."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.huntHint)): [
                "Look at this part of the picture.", "Let's look a little closer here.", "Try looking where the picture glows."
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.huntSuccess)): [
                "You found Oinky!", "There he is! You spotted Oinky.", "Yes, that's Oinky the pig!"
            ],
            TemplateKey(move: .clarifyMove, context: .slot(.huntContinue)): [
                "Oinky is very sneaky. Let's keep reading.", "We can look for Oinky again. Let's read on.", "Tap me when you're ready to keep reading."
            ],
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
