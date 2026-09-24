/// Ported verbatim from `AITeacherService.extractPreference`. Deliberately not merged with
/// `TopicMatcher` — its coverage is a strict subset (funny/pig/carrot/bunny only) and it
/// feeds `StorySessionProfile.likedTopics`, a separate `String`-typed concept on the app
/// side, not `StoryTopic`.
enum PreferenceExtractor {
    static func extract(from normalized: String) -> String? {
        if normalized.contains("funny") {
            return "funny parts"
        }
        if normalized.contains("pig") || normalized.contains("oinky") {
            return "Oinky"
        }
        if normalized.contains("carrot") {
            return "carrots"
        }
        if normalized.contains("bunny") || normalized.contains("rabbit") {
            return "bunnies"
        }
        return nil
    }
}
