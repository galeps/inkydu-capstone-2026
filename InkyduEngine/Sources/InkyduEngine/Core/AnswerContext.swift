/// Engine-owned stand-in for the app's `StoryInteraction` — decouples the classifier from
/// any app-side type. The app maps `StoryInteraction` to this at the call site.
public struct AnswerContext: Equatable, Sendable {
    public let expectedAnswer: String?
    public let answerAliases: [String]
    public let choices: [String]
    public let attemptCount: Int

    public init(
        expectedAnswer: String? = nil,
        answerAliases: [String] = [],
        choices: [String] = [],
        attemptCount: Int = 0
    ) {
        self.expectedAnswer = expectedAnswer
        self.answerAliases = answerAliases
        self.choices = choices
        self.attemptCount = attemptCount
    }
}
