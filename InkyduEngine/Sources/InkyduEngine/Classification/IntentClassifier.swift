/// Ported verbatim (same string logic, re-typed against `AnswerContext`) from
/// `AITeacherService.swift`'s `isRepeatRequest`/`isNextPageRequest`/`isQuestionIntent`/
/// `isEmotionalReaction`/`meaningMatchesExpectedAnswer`/`tokenOverlapScore`/
/// `hasLooseTokenMatch`/`isLikelyAnswerAttempt`.
enum IntentClassifier {
    static func classify(normalized: String, answerContext: AnswerContext) -> Intent {
        if normalized.isEmpty {
            return .unclear
        }
        if isRepeatRequest(normalized) {
            return .repeatRequest
        }
        if isNextPageRequest(normalized) {
            return .nextPageRequest
        }
        if isEmotionalReaction(normalized) {
            return .emotionalReaction
        }
        if isQuestionIntent(normalized) {
            return .askQuestion
        }
        if answerContext.expectedAnswer != nil || !answerContext.choices.isEmpty {
            if meaningMatchesExpectedAnswer(normalized, answerContext) {
                return .answerQuestion
            }
            if isLikelyAnswerAttempt(normalized, answerContext) {
                return .answerQuestion
            }
        }
        return .comment
    }

    static func isRepeatRequest(_ normalized: String) -> Bool {
        normalized.contains("again")
            || normalized.contains("repeat")
            || normalized.contains("read it again")
            || normalized.contains("say it again")
    }

    static func isNextPageRequest(_ normalized: String) -> Bool {
        normalized.contains("next page")
            || normalized.contains("turn the page")
            || normalized.contains("go next")
            || normalized == "next"
    }

    static func isQuestionIntent(_ normalized: String) -> Bool {
        normalized.hasPrefix("why")
            || normalized.hasPrefix("what")
            || normalized.hasPrefix("how")
            || normalized.hasPrefix("who")
            || normalized.hasPrefix("where")
    }

    static func isEmotionalReaction(_ normalized: String) -> Bool {
        normalized.contains("scared")
            || normalized.contains("sad")
            || normalized.contains("mad")
            || normalized.contains("upset")
            || normalized.contains("i dont like")
    }

    static func meaningMatchesExpectedAnswer(_ normalized: String, _ answerContext: AnswerContext) -> Bool {
        var acceptableAnswers = answerContext.answerAliases
        if let expectedAnswer = answerContext.expectedAnswer {
            acceptableAnswers.insert(expectedAnswer, at: 0)
        }

        let normalizedAnswers = acceptableAnswers
            .map(TextNormalizer.normalize)
            .filter { !$0.isEmpty }

        return normalizedAnswers.contains { candidate in
            candidate == normalized
                || normalized.contains(candidate)
                || candidate.contains(normalized)
                || tokenOverlapScore(lhs: normalized, rhs: candidate) >= 0.7
                || hasLooseTokenMatch(lhs: normalized, rhs: candidate)
        }
    }

    static func isLikelyAnswerAttempt(_ normalized: String, _ answerContext: AnswerContext) -> Bool {
        var candidates = answerContext.choices
        candidates.append(contentsOf: answerContext.answerAliases)
        if let expectedAnswer = answerContext.expectedAnswer {
            candidates.append(expectedAnswer)
        }

        let normalizedCandidates = candidates
            .map(TextNormalizer.normalize)
            .filter { !$0.isEmpty }

        return normalizedCandidates.contains { candidate in
            candidate == normalized
                || normalized.contains(candidate)
                || candidate.contains(normalized)
                || tokenOverlapScore(lhs: normalized, rhs: candidate) >= 0.6
                || hasLooseTokenMatch(lhs: normalized, rhs: candidate)
        }
    }

    static func tokenOverlapScore(lhs: String, rhs: String) -> Double {
        let lhsTokens = Set(lhs.split(separator: " ").map(String.init))
        let rhsTokens = Set(rhs.split(separator: " ").map(String.init))

        guard !lhsTokens.isEmpty, !rhsTokens.isEmpty else {
            return 0
        }

        let sharedCount = lhsTokens.intersection(rhsTokens).count
        return Double(sharedCount) / Double(max(lhsTokens.count, rhsTokens.count))
    }

    static func hasLooseTokenMatch(lhs: String, rhs: String) -> Bool {
        let lhsTokens = lhs.split(separator: " ").map(String.init)
        let rhsTokens = rhs.split(separator: " ").map(String.init)

        for lhsToken in lhsTokens {
            for rhsToken in rhsTokens {
                let shorterLength = min(lhsToken.count, rhsToken.count)
                guard shorterLength >= 3 else { continue }

                if lhsToken.hasPrefix(rhsToken) || rhsToken.hasPrefix(lhsToken) {
                    return true
                }

                let lhsPrefix = String(lhsToken.prefix(3))
                let rhsPrefix = String(rhsToken.prefix(3))
                if lhsPrefix == rhsPrefix && abs(lhsToken.count - rhsToken.count) <= 3 {
                    return true
                }
            }
        }

        return false
    }
}
