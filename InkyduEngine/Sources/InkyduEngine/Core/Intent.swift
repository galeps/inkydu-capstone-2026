public enum Intent: String, CaseIterable, Codable, Hashable, Sendable {
    case answerQuestion
    case askQuestion
    case repeatRequest
    case nextPageRequest
    case emotionalReaction
    case comment
    case offTopic
    case unclear
}
