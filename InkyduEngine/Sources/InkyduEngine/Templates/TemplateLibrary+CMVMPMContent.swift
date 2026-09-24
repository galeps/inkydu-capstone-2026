/// Net new — today's app does no real comprehension/vocabulary/prediction dialogic moves
/// (that prompt content lives in story data, not `TeacherResponses.swift`, and stays
/// app/`StoryModels`-owned through P1). These are thin, non-scene-grounded placeholders
/// sourced from `docs/Inkydu_Safety_Reference_for_head_Start.md` §1's copy-ready examples,
/// stocked only so every `TeacherMoveID` has content for the exhaustive test and for
/// `MoveSelector` to always resolve to a populated bucket. Flagged in the PR as thin/
/// placeholder pending `docs/ROADMAP.md` P2's `SceneFSM` giving these moves real
/// scene-grounded material.
extension TemplateLibrary {
    static func cmVmPmContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .comprehensionMove, context: .slot(.comprehensionGeneric)): [
                "What happened first?",
                "Who is this?",
                "Where are they?"
            ],
            TemplateKey(move: .vocabularyMove, context: .slot(.vocabularyGeneric)): [
                "Let's think about what that word means."
            ],
            TemplateKey(move: .predictionMove, context: .slot(.predictionGeneric)): [
                "What do you think will happen next?",
                "I wonder what happens next."
            ]
        ]
    }
}
