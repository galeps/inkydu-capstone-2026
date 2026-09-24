/// Pure, stateless, total function from `TurnContext` to `TemplateKey`. Deliberately NOT a
/// state machine — no state is carried across turns; that's `SceneFSM`, P2 scope
/// (`docs/ROADMAP.md`). `safety == .s2Escalate` always wins first, regardless of intent or
/// confidence — this is what `SafetyBypassTests` proves. `safety == .s1Caution` wins next,
/// also regardless of intent or confidence, routing to a gentle redirect rather than the
/// full safety-boundary refusal reserved for S2 — this is `CautionRedirectTests`.
enum MoveSelector {
    static func templateKey(for context: TurnContext) -> TemplateKey {
        guard context.safety != .s2Escalate else {
            return TemplateKey(move: .safetyBoundary, context: .slot(.safetyRedirectGeneric))
        }

        guard context.safety != .s1Caution else {
            return TemplateKey(move: .redirectMove, context: .slot(.cautionRedirect))
        }

        switch context.intent {
        case .unclear:
            return TemplateKey(move: .clarifyMove, context: .slot(.speechUnclear))

        case .repeatRequest:
            return TemplateKey(move: .readingMove, context: .slot(.replayRequest))

        case .nextPageRequest:
            return TemplateKey(move: .readingMove, context: .slot(.nextPage))

        case .emotionalReaction:
            return TemplateKey(move: .affirmationMove, context: .slot(.comfort))

        case .askQuestion:
            if let topic = context.topicHint {
                return TemplateKey(move: .redirectMove, context: .topic(topic))
            }
            return TemplateKey(move: .comprehensionMove, context: .slot(.comprehensionGeneric))

        case .answerQuestion:
            switch context.confidence {
            case .c3Strong:
                if let topic = context.topicHint {
                    let topicKey = TemplateKey(move: .affirmationMove, context: .topic(topic))
                    if TemplateLibrary.standard.hasContent(for: topicKey) {
                        return topicKey
                    }
                }
                return TemplateKey(move: .affirmationMove, context: .slot(.genericPraise))
            case .c2Adequate:
                return TemplateKey(move: .clarifyMove, context: .slot(.incorrectAnswerPrefix))
            case .c1Weak:
                return TemplateKey(move: .redirectMove, context: .slot(.revealAnswer))
            case .c0Unclear:
                return TemplateKey(move: .clarifyMove, context: .slot(.speechUnclear))
            }

        case .comment, .offTopic:
            if let topic = context.topicHint {
                return TemplateKey(move: .redirectMove, context: .topic(topic))
            }
            return TemplateKey(move: .redirectMove, context: .slot(.genericRedirect))
        }
    }
}
