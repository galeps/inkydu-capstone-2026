/// Ported verbatim from `Inkydu/TeacherResponses.swift`'s `redirectReplies`, `revealReplies`,
/// `genericConversationReplies` arrays, plus all 11 `storyTopicReply`/`whyReplies`/
/// `favoriteReplies` topic buckets. Total over `StoryTopic` — every topic has an entry here
/// (unlike `AF`, which is intentionally partial). Also holds `cautionRedirect`, the S1
/// safety-wiring content (net new, not ported — gentle redirect for ambiguous/caution
/// input, distinct from SB's explicit refusal reserved for S2).
extension TemplateLibrary {
    static func rdContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .redirectMove, context: .slot(.cautionRedirect)): [
                "Let's keep reading our story.",
                "Let's get back to our book.",
                "Let's turn back to the story."
            ],
            TemplateKey(move: .redirectMove, context: .slot(.questionRedirect)): [
                "I heard you. Let's try this question.",
                "That was a good thought. Now let's answer this one.",
                "Let's answer this question together."
            ],
            TemplateKey(move: .redirectMove, context: .slot(.revealAnswer)): [
                "It was Oinky the pig.",
                "The answer was Oinky.",
                "They became friends at the end.",
                "They pulled carrots from the garden."
            ],
            TemplateKey(move: .redirectMove, context: .slot(.genericRedirect)): [
                "I like hearing your idea. Let's keep reading.",
                "That is a good thought. Let's read more.",
                "I love hearing what you think. Let's keep going."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.bunny)): [
                "Yes, a bunny! Let's keep reading.",
                "That's a bunny! Let's read some more.",
                "You found the bunny! Let's keep going."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.billyBob)): [
                "Billy Bob is trying to help.",
                "Billy Bob wants them to be kind.",
                "Billy Bob is a good helper."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.pig)): [
                "Yes, that's Oinky the pig!",
                "Oinky was being very silly.",
                "That pig was very sneaky."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.carrots)): [
                "Yes, carrots! Let's keep reading.",
                "Those are carrots! Let's read more.",
                "Carrots, yes! Let's keep going."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.friends)): [
                "Yes, they become friends.",
                "I like when they become friends.",
                "They turn into friends at the end."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.loud)): [
                "They were being very loud.",
                "Yes, that was a noisy part.",
                "That part was loud and busy."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.kindness)): [
                "I like it best when friends are kind.",
                "Kind words are better than fighting.",
                "I like when they make peace."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.funny)): [
                "That part made me smile too.",
                "I thought that part was funny too.",
                "That was a silly part."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.sad)): [
                "It got better when they made peace.",
                "I was glad it turned out happy.",
                "I like the happy ending best."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.why)): [
                "They were upset before they talked it out.",
                "They needed to talk and calm down.",
                "They had a big mix-up at first."
            ],
            TemplateKey(move: .redirectMove, context: .topic(.favoritePart)): [
                "That is a wonderful favorite part.",
                "I like hearing your favorite part.",
                "That sounds like a fun part to love."
            ]
        ]
    }
}
