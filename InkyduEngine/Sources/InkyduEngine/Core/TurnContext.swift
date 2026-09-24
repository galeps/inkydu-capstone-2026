/// The P1-scoped stand-in for a full FSM state (`docs/ARCHITECTURE.md`'s `SceneFSM` is
/// P2 scope). This is exactly what `ExhaustiveSelectResponseTests` enumerates:
/// `Intent × Confidence × Safety × (StoryTopic? )`.
public struct TurnContext: Hashable, Codable, Sendable {
    public var intent: Intent
    public var confidence: Confidence
    public var safety: Safety
    public var topicHint: StoryTopic?

    public init(intent: Intent, confidence: Confidence, safety: Safety, topicHint: StoryTopic? = nil) {
        self.intent = intent
        self.confidence = confidence
        self.safety = safety
        self.topicHint = topicHint
    }
}
