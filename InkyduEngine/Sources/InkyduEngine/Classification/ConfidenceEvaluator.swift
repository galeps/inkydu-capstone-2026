/// Net-new (no existing confidence scale anywhere in the codebase — `docs/GAP_ANALYSIS.md`
/// Gap #2). Pure function of transcript + intent + answer-context ONLY — never reads
/// `Safety`. This is what makes the confidence/safety independence structural rather than
/// a convention: there is no `Safety` parameter for this function to consult even if it
/// wanted to. Semantics follow `docs/Safety-Processing-Teacher_Moves.md`'s C3/C2/C1
/// meanings (clear intent / partial signal / unclear-babble), without that doc's C0-as-
/// unsafe conflation, which `docs/DECISIONS.md` #1 and Gap #4 already reject in favor of
/// the patent's independent-scales model.
enum ConfidenceEvaluator {
    static func evaluate(normalized: String, intent: Intent, answerContext: AnswerContext) -> Confidence {
        if normalized.isEmpty {
            return .c0Unclear
        }

        switch intent {
        case .repeatRequest, .nextPageRequest, .askQuestion, .emotionalReaction:
            return .c3Strong
        case .answerQuestion:
            if IntentClassifier.meaningMatchesExpectedAnswer(normalized, answerContext) {
                return .c3Strong
            }
            return answerContext.attemptCount >= 1 ? .c1Weak : .c2Adequate
        case .comment:
            return TopicMatcher.detect(in: normalized) != nil ? .c2Adequate : .c1Weak
        case .offTopic:
            return .c1Weak
        case .unclear:
            return .c0Unclear
        }
    }
}
