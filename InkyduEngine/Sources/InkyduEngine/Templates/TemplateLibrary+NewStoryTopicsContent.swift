/// Redirect content for the story-specific topics added alongside stories 2-7
/// (`docs/GAP_ANALYSIS.md` follow-up: `TopicMatcher`/`TemplateLibrary+RDContent.swift`
/// originally only covered Bunnyfield's vocabulary, so every comment on any other story
/// silently fell through to the single generic redirect line). Every `StoryTopic` case
/// added here needs an entry — enforced by `TemplateLibraryCoverageTests
/// .testEveryStoryTopicHasARedirectEntry`. Intentionally not added to `afContent()`:
/// affirmation topic coverage stays exactly the four originally-ported topics.
extension TemplateLibrary {
    static func newStoryTopicsContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .redirectMove, context: .topic(.bears)): [
                "I like the three bears too!",
                "The bears were surprised to find someone in their beds!",
                "Those bears seemed pretty friendly, didn't they?"
            ],
            TemplateKey(move: .redirectMove, context: .topic(.porridge)): [
                "That porridge looked yummy!",
                "I bet that porridge smelled good.",
                "Warm porridge sounds cozy, doesn't it?"
            ],
            TemplateKey(move: .redirectMove, context: .topic(.brokenChair)): [
                "Oh no, that little chair broke!",
                "That chair had a big surprise.",
                "I wonder how they'll fix that chair."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.wolf)): [
                "That wolf sure was tricky!",
                "I wonder what the wolf was thinking.",
                "The wolf tried something silly, didn't he?"
            ],
            TemplateKey(move: .redirectMove, context: .topic(.grandmother)): [
                "I love visiting grandparents too!",
                "Grandmother's cottage sounded cozy.",
                "That was kind, bringing treats to grandmother."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.pigHouses)): [
                "That straw house didn't stand a chance!",
                "Building takes hard work, just like those bricks.",
                "I liked the stick house too, but bricks are stronger."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.raceAnimals)): [
                "That race was so exciting!",
                "Slow and steady really can win, can't it?",
                "I liked cheering for both of them."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.troll)): [
                "That troll was pretty grumpy under the bridge!",
                "I wonder what the troll will do next.",
                "Crossing that bridge took courage!"
            ],
            TemplateKey(move: .redirectMove, context: .topic(.goats)): [
                "Those billy goats were brave!",
                "I liked the littlest goat best.",
                "The goats worked together so well."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.instruments)): [
                "I love learning about new instruments!",
                "That instrument sounded like fun to play.",
                "Music makes everything more fun, doesn't it?"
            ]
        ]
    }
}
