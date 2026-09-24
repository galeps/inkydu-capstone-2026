/// Closed set of today's recognizable conversational hooks, ported from
/// `AITeacherService.storyTopicReply`/`fallbackConversationReply` — a mix of subject-matter
/// topics and two conversational modes (`why`, `favoritePart`) that the ported code treats
/// the same way as topics.
public enum StoryTopic: String, CaseIterable, Codable, Hashable, Sendable {
    case bunny
    case billyBob
    case pig
    case carrots
    case friends
    case loud
    case kindness
    case funny
    case sad
    case why
    case favoritePart

    // Story 2 (Goldilocks and the Three Bears)
    case bears
    case porridge
    case brokenChair

    // Shared between story 3 (Little Red Riding Hood) and story 4 (The Three Little
    // Pigs) — both feature a wolf antagonist, and this topic's content is written
    // generically enough to be true in either story.
    case wolf
    // Story 3 only
    case grandmother

    // Story 4 (The Three Little Pigs) — deliberately not `.pig`, which already carries
    // Bunnyfield-specific Oinky content that would be wrong here.
    case pigHouses

    // Story 5 (The Tortoise and the Hare)
    case raceAnimals

    // Story 6 (The Three Billy Goats Gruff)
    case troll
    case goats

    // Story 7 (It's Mountain Music to My Ears)
    case instruments
}
