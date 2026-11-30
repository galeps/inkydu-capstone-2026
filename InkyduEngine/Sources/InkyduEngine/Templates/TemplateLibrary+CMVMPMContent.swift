/// Comprehension / vocabulary / prediction content. Scheduled story questions themselves
/// live in each story pack's `content.json`, not here.
///
/// - The `bunnyfield*` slots are scene-grounded comment beats, referenced by the Bunnyfield
///   story pack's pages (see `StoryDocument`'s comment-beat mapping and
///   `docs/BUNNYFIELD_INTERACTIONS.md`).
/// - The `*Generic` slots remain thin, non-scene-grounded fallbacks sourced from
///   `docs/Inkydu_Safety_Reference_for_head_Start.md` §1's copy-ready examples, so every
///   `TeacherMoveID` has content for the exhaustive test and `MoveSelector` always
///   resolves to a populated bucket.
extension TemplateLibrary {
    static func cmVmPmContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .comprehensionMove, context: .slot(.bunnyfieldCover)): [
                "Wow, look at all the bunnies on both sides!",
                "There are so many bunnies in this picture.",
                "Look at the two families of bunnies."
            ],
            TemplateKey(move: .predictionMove, context: .slot(.bunnyfieldMissing)): [
                "Hmm, Oinky is missing. What do you think happened?",
                "I wonder where Oinky went.",
                "What do you think happened to Oinky?"
            ],
            TemplateKey(move: .comprehensionMove, context: .slot(.bunnyfieldCalm)): [
                "Billy Bob wants the bunnies to talk together.",
                "Look at Billy Bob trying to calm the bunnies.",
                "Billy Bob wants to set things right."
            ],
            TemplateKey(move: .comprehensionMove, context: .slot(.bunnyfieldUpset)): [
                "Do they still look upset, or calm now?",
                "How do the bunnies look on their walk home?",
                "I wonder how those bunnies are feeling."
            ],
            TemplateKey(move: .predictionMove, context: .slot(.bunnyfieldPrediction)): [
                "What do you think might happen next if they keep fighting?",
                "I wonder what the bunnies will do next.",
                "What might happen if the bunnies keep arguing?"
            ],
            TemplateKey(move: .comprehensionMove, context: .slot(.bunnyfieldSand)): [
                "Why did they dump sand on the garden?",
                "Look at all that sand in the garden.",
                "What happened to the garden?"
            ],
            TemplateKey(move: .comprehensionMove, context: .slot(.bunnyfieldResolution)): [
                "Billy Bob wants both families to stop fighting.",
                "Billy Bob wants everyone to sit down and talk.",
                "The bunnies can talk together over carrot juice."
            ],
            TemplateKey(move: .comprehensionMove, context: .slot(.comprehensionGeneric)): [
                "What happened first?",
                "Who is this?",
                "Where are they?"
            ],
            TemplateKey(move: .vocabularyMove, context: .slot(.vocabularyGeneric)): [
                "Let's think about what that word means.",
                "What do you think that word means?",
                "Let's listen for that word in our story."
            ],
            TemplateKey(move: .predictionMove, context: .slot(.predictionGeneric)): [
                "What do you think will happen next?",
                "I wonder what happens next.",
                "What might happen on the next page?"
            ]
        ]
    }
}
