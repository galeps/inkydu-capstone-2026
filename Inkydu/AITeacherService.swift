import Foundation
import InkyduEngine

/// Thin adapter over `InkyduEngine`. Translates `StoryPage`/`StoryInteraction` into the
/// engine's `AnswerContext`, calls `classify`, then reconstructs the same
/// `InkyduTurnPlan`/`ChildIntent`/`TeachingMove` branch outcomes the old ad hoc
/// `fallbackPlan` produced — same behavior, engine-backed instead of hand-rolled. All
/// child-facing text now comes from `engine.line(for:)`/template lookups; nothing here
/// constructs a spoken string itself. Name extraction is not ported — deleted, per
/// `docs/DECISIONS.md`/`docs/GAP_ANALYSIS.md` Gap #7.
final class AITeacherService {
    private let engine = InkyduEngine()

    func planTurn(
        page: StoryPage,
        childUtterance: String,
        sessionProfile: StorySessionProfile,
        attemptCount: Int
    ) async -> InkyduTurnPlan {
        let cleanedUtterance = childUtterance.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanedUtterance.isEmpty else {
            return InkyduTurnPlan.fallback(
                spokenReply: speechUnclearReply(),
                childIntent: .unclear,
                teachingMove: .repeatQuestion
            )
        }

        return fallbackPlan(
            page: page,
            childUtterance: cleanedUtterance,
            attemptCount: attemptCount
        )
    }

    private func fallbackPlan(
        page: StoryPage,
        childUtterance: String,
        attemptCount: Int
    ) -> InkyduTurnPlan {
        let interaction = StoryInteractionFactory.resolvedInteraction(for: page)
        let answerContext = AnswerContext(
            expectedAnswer: interaction?.expectedAnswer,
            answerAliases: interaction?.answerAliases ?? [],
            choices: interaction?.choices ?? [],
            attemptCount: attemptCount
        )

        let classification = engine.classify(transcript: childUtterance, answerContext: answerContext)
        let normalized = TextNormalizer.normalize(childUtterance)
        let notablePreference = classification.notablePreference
        // Surfaced only for the developer debug overlay (ContentView.DebugOverlayView) —
        // never consulted by any of the branching logic below.
        let debugIntent = classification.intent.rawValue
        let debugConfidence = classification.confidence.rawValue
        let debugSafety = classification.safety.rawValue

        // Safety is independent of confidence and must precede every intent branch,
        // including correct answers, page navigation, and child questions.
        if classification.safety != .s0Normal {
            let response = engine.selectResponse(for: TurnContext(
                intent: classification.intent, confidence: classification.confidence,
                safety: classification.safety, topicHint: classification.topicHint
            ))
            return .fallback(
                spokenReply: response.text, teachingMove: .continueStory,
                shouldAdvance: true, debugIntent: debugIntent,
                debugConfidence: debugConfidence, debugSafety: debugSafety
            )
        }

        switch classification.intent {
        case .unclear:
            return InkyduTurnPlan.fallback(
                spokenReply: speechUnclearReply(),
                childIntent: .unclear,
                teachingMove: .repeatQuestion,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .repeatRequest:
            return InkyduTurnPlan.fallback(
                spokenReply: line(.readingMove, .slot(.replayRequest)),
                childIntent: .repeatRequest,
                teachingMove: .continueStory,
                shouldRepeatPage: true,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .nextPageRequest:
            return InkyduTurnPlan.fallback(
                spokenReply: line(.readingMove, .slot(.nextPage)),
                childIntent: .nextPageRequest,
                teachingMove: .continueStory,
                shouldAdvance: true,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .emotionalReaction:
            return InkyduTurnPlan.fallback(
                spokenReply: line(.affirmationMove, .slot(.comfort)),
                childIntent: .emotionalReaction,
                teachingMove: .comfort,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .askQuestion:
            return InkyduTurnPlan.fallback(
                spokenReply: conversationalReply(topicHint: classification.topicHint, normalized: normalized, page: page),
                childIntent: .askQuestion,
                teachingMove: .answerChildQuestion,
                shouldAdvance: interaction == nil,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .answerQuestion:
            return answerQuestionPlan(
                confidence: classification.confidence,
                interaction: interaction,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .comment, .offTopic:
            return commentPlan(
                topicHint: classification.topicHint,
                normalized: normalized,
                page: page,
                interaction: interaction,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )
        }
    }

    private func answerQuestionPlan(
        confidence: Confidence,
        interaction: StoryInteraction?,
        notablePreference: String?,
        debugIntent: String?,
        debugConfidence: String?,
        debugSafety: String?
    ) -> InkyduTurnPlan {
        switch confidence {
        case .c3Strong:
            return InkyduTurnPlan.fallback(
                spokenReply: correctAnswerReply(for: interaction?.expectedAnswer),
                childIntent: .answerQuestion,
                teachingMove: .praise,
                isCorrect: true,
                shouldAdvance: true,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .c1Weak:
            return InkyduTurnPlan.fallback(
                spokenReply: interaction?.answerReveal ?? line(.redirectMove, .slot(.revealAnswer)),
                childIntent: .answerQuestion,
                teachingMove: .revealAnswer,
                shouldAdvance: true,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )

        case .c2Adequate, .c0Unclear:
            let (reply, segments) = incorrectAnswerReply(hint: interaction?.hint)
            return InkyduTurnPlan.fallback(
                spokenReply: reply,
                narrationSegments: segments,
                childIntent: .answerQuestion,
                teachingMove: .giveHint,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )
        }
    }

    /// Matches the original `fallbackPlan`'s "not a likely answer attempt" branch: when
    /// there's a pending question the child didn't answer, the reply is topic-only
    /// (`storyTopicReply`'s narrower scope — no why/favorite-part fallback), and the turn
    /// asks the same question again via `wantsFollowUpQuestion`.
    private func commentPlan(
        topicHint: StoryTopic?,
        normalized: String,
        page: StoryPage,
        interaction: StoryInteraction?,
        notablePreference: String?,
        debugIntent: String?,
        debugConfidence: String?,
        debugSafety: String?
    ) -> InkyduTurnPlan {
        if let interaction, interaction.expectedAnswer != nil {
            let reply = topicHint.map { line(.redirectMove, .topic($0)) } ?? line(.redirectMove, .slot(.questionRedirect))
            return InkyduTurnPlan.fallback(
                spokenReply: reply,
                childIntent: .comment,
                teachingMove: .continueStory,
                wantsFollowUpQuestion: true,
                followUpQuestion: interaction.prompt,
                notablePreference: notablePreference,
                debugIntent: debugIntent,
                debugConfidence: debugConfidence,
                debugSafety: debugSafety
            )
        }

        return InkyduTurnPlan.fallback(
            spokenReply: conversationalReply(topicHint: topicHint, normalized: normalized, page: page),
            childIntent: .comment,
            teachingMove: .continueStory,
            shouldAdvance: true,
            notablePreference: notablePreference,
            debugIntent: debugIntent,
            debugConfidence: debugConfidence,
            debugSafety: debugSafety
        )
    }

    /// Matches the original `fallbackConversationReply`: topic reply, else "why", else the
    /// page-12 favorite-part reflection, else a generic conversational redirect. "why" and
    /// "favoritePart" are deliberately not part of the engine's own topic detection (see
    /// `TopicMatcher`'s doc comment) — reproduced here at the same priority the original
    /// code used.
    private func conversationalReply(topicHint: StoryTopic?, normalized: String, page: StoryPage) -> String {
        if let topicHint {
            return line(.redirectMove, .topic(topicHint))
        }
        if normalized.contains("why") {
            return line(.redirectMove, .topic(.why))
        }
        if page.pageID == "12" {
            return line(.redirectMove, .topic(.favoritePart))
        }
        return line(.redirectMove, .slot(.genericRedirect))
    }

    private func correctAnswerReply(for expectedAnswer: String?) -> String {
        let normalizedExpected = TextNormalizer.normalize(expectedAnswer ?? "")
        switch normalizedExpected {
        case "loud":
            return line(.affirmationMove, .topic(.loud))
        case "carrots", "carrot":
            return line(.affirmationMove, .topic(.carrots))
        case "oinky", "pig":
            return line(.affirmationMove, .topic(.pig))
        case "friends":
            return line(.affirmationMove, .topic(.friends))
        default:
            return line(.affirmationMove, .slot(.genericPraise))
        }
    }

    // Returns both the combined display string (unchanged, for `bubbleText`) and
    // the individually-approved pieces it's made of — `prefix` and `cleanedHint`
    // each independently resolve a pre-rendered Sarah audio file (both are already
    // separately enumerated by scripts/render-narration.py: `prefix` is an
    // InkyduEngine template line, the hint is a story JSON `interaction.hint`
    // field); the concatenation `"\(prefix) \(cleanedHint)"` never was rendered as
    // its own single asset, which is what fell back to on-device
    // AVSpeechSynthesizer (Apple/Samantha voice) on a wrong answer with a
    // configured hint. See `InkyduTurnPlan.narrationSegments`.
    private func incorrectAnswerReply(hint: String?) -> (String, [String]) {
        let prefix = line(.clarifyMove, .slot(.incorrectAnswerPrefix))
        let cleanedHint = hint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !cleanedHint.isEmpty else {
            return (prefix, [prefix])
        }
        return ("\(prefix) \(cleanedHint)", [prefix, cleanedHint])
    }

    private func speechUnclearReply() -> String {
        line(.clarifyMove, .slot(.speechUnclear))
    }

    private func line(_ move: TeacherMoveID, _ context: TemplateContext) -> String {
        engine.line(for: TemplateKey(move: move, context: context)).text
    }
}
