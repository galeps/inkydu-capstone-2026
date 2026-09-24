public struct ClassificationResult: Equatable, Sendable {
    public let intent: Intent
    public let confidence: Confidence
    public let safety: Safety
    public let topicHint: StoryTopic?
    /// Ported from `AITeacherService.extractPreference` (`PreferenceExtractor`, engine-internal).
    /// Surfaced here rather than exposing the extractor itself, since it's the only piece of
    /// `PreferenceExtractor`'s output the app needs. Deliberately separate from
    /// `topicHint`/`StoryTopic` — this feeds `StorySessionProfile.likedTopics`, a
    /// `String`-typed concept on the app side, and its coverage is a strict subset.
    public let notablePreference: String?

    public init(
        intent: Intent,
        confidence: Confidence,
        safety: Safety,
        topicHint: StoryTopic? = nil,
        notablePreference: String? = nil
    ) {
        self.intent = intent
        self.confidence = confidence
        self.safety = safety
        self.topicHint = topicHint
        self.notablePreference = notablePreference
    }
}
