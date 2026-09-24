/// Explicit conversation state for the "Ask Inkydu" live-conversation flow. Views render
/// this state; they never independently decide page progression — that stays owned by
/// `StoryController`/`StoryExperienceViewModel`, exactly as it already is for the
/// scheduled comprehension-question flow.
enum StoryConversationState: Equatable {
    case idle
    case narrating
    case askingPrompt
    case preparingConversation
    case listening
    case understanding
    case agentSpeaking
    case givingLocalFeedback
    case showingFallbackChoices
    case pausedForChildQuestion
    case resumingNarration
    case advancing
    case completed
    case networkUnavailable
    case error
}
