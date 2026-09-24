/// Ported from `AITeacherService.storyTopicReply`'s keyword matching (reply strings moved
/// to `TemplateLibrary+RDContent.swift`/`TemplateLibrary+AFContent.swift`). Scoped to
/// exactly `storyTopicReply`'s original 9 topics — `.why` and `.favoritePart` are valid
/// `StoryTopic`/`TemplateKey` values (both have real ported content) but are deliberately
/// NOT auto-detected here, because in the original code they were special-cased inside
/// `fallbackConversationReply` (checked only after `storyTopicReply` failed, and only from
/// specific call sites), not part of `storyTopicReply`'s own matching. The app reproduces
/// that same two-tier priority explicitly (see `AITeacherService.swift`) rather than
/// collapsing it into one keyword list, to avoid silently changing behavior for callers
/// that only ever wanted the narrower 9-topic match (e.g. the "not a likely answer
/// attempt" branch, which in the original code never falls back to a why/favorite reply).
enum TopicMatcher {
    static func detect(in normalized: String) -> StoryTopic? {
        if normalized.contains("bunny") || normalized.contains("rabbit") {
            return .bunny
        }
        if normalized.contains("billy") || normalized.contains("bob") {
            return .billyBob
        }
        if normalized.contains("pig") || normalized.contains("oinky") {
            return .pig
        }
        if normalized.contains("carrot") {
            return .carrots
        }
        if normalized.contains("friend")
            || normalized.contains("pals")
            || normalized.contains("truce") {
            return .friends
        }
        if normalized.contains("loud")
            || normalized.contains("noisy")
            || normalized.contains("din")
            || normalized.contains("ruckus") {
            return .loud
        }
        if normalized.contains("fight") || normalized.contains("mad") {
            return .kindness
        }
        if normalized.contains("funny") {
            return .funny
        }
        if normalized.contains("sad") {
            return .sad
        }
        if normalized.contains("bear") {
            return .bears
        }
        if normalized.contains("porridge") || normalized.contains("oatmeal") {
            return .porridge
        }
        if normalized.contains("chair") {
            return .brokenChair
        }
        if normalized.contains("wolf") {
            return .wolf
        }
        if normalized.contains("grandma") || normalized.contains("grandmother") {
            return .grandmother
        }
        if normalized.contains("straw")
            || normalized.contains("stick")
            || normalized.contains("brick")
            || normalized.contains("chimney") {
            return .pigHouses
        }
        if normalized.contains("tortoise") || normalized.contains("turtle") || normalized.contains("hare") {
            return .raceAnimals
        }
        if normalized.contains("troll") || normalized.contains("bridge") {
            return .troll
        }
        if normalized.contains("goat") {
            return .goats
        }
        if normalized.contains("banjo")
            || normalized.contains("fiddle")
            || normalized.contains("mandolin")
            || normalized.contains("washboard")
            || normalized.contains("dulcimer")
            || normalized.contains("spoon") {
            return .instruments
        }
        return nil
    }
}
