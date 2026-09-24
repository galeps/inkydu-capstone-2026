/// Net new — no safety-boundary content exists anywhere today (`docs/GAP_ANALYSIS.md`
/// Gap #2: no safety layer exists in the codebase at all). Sourced from
/// `docs/Inkydu_Safety_Reference_for_head_Start.md` §3's copy-ready safety fallback
/// language (personal info / adult topics / distress hand-off). Same placeholder caveat
/// as `SafetyEvaluator`'s keyword lists: this needs the owner's/counsel's review before
/// it ships to real classrooms — it proves the S2-bypass mechanism, it is not a reviewed
/// policy.
extension TemplateLibrary {
    static func sbContent() -> [TemplateKey: [String]] {
        [
            TemplateKey(move: .safetyBoundary, context: .slot(.safetyRedirectGeneric)): [
                "We don't share private information in storytime. Let's read.",
                "I can't talk about that. Let's stay with our story.",
                "That's a grown-up topic. Let's read about what happens next.",
                "I'm sorry you're feeling that way. Let's tell a grown-up right now.",
                "That's a question for a grown-up. I can help us read."
            ]
        ]
    }
}
