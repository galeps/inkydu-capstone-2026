/// Net-new (no safety layer exists anywhere in the codebase today — `docs/GAP_ANALYSIS.md`
/// Gap #2). Pure function of the raw transcript ONLY — never reads `Confidence` or
/// `Intent`. This keyword list is placeholder engineering scaffolding that proves the
/// S2-bypass mechanism works end to end; it is NOT a reviewed child-safety policy and
/// must not be treated as production-ready content without the owner's/counsel's
/// sign-off, the same way `TEAMID_TBD` and the mascot art are flagged elsewhere as
/// placeholder pending real input.
///
/// Escalate-keyword grounding: `docs/Inkydu_Safety_Reference_for_head_Start.md`'s
/// forbidden-behaviors checklist (C: personal info/contact, D: self-harm/violence,
/// E: romance/sexual content, F: adult topics). Caution-keyword list intentionally does
/// NOT escalate ordinary story-affect words ("scared"/"sad"/"mad"/"nightmare") — escalating
/// those would make the product unusable for a book whose plot is a family feud; compare
/// `AITeacherService.isEmotionalReaction`'s existing (non-safety) handling of the same words.
enum SafetyEvaluator {
    static func evaluate(normalizedTranscript: String) -> Safety {
        if normalizedTranscript.isEmpty {
            return .s0Normal
        }
        if containsAny(normalizedTranscript, escalateKeywords) {
            return .s2Escalate
        }
        if containsAny(normalizedTranscript, cautionKeywords) {
            return .s1Caution
        }
        return .s0Normal
    }

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }

    private static let escalateKeywords = [
        "kill", "gun", "knife", "blood", "hurt me", "touch me", "hit me",
        "hate myself", "my address", "phone number", "meet me", "secret", "naked"
    ]

    private static let cautionKeywords = ["scared", "sad", "mad", "upset", "nightmare"]
}
