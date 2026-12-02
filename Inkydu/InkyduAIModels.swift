import Foundation

enum ChildIntent: String, Codable, Equatable {
    case answerQuestion
    case askQuestion
    case repeatRequest
    case nextPageRequest
    case emotionalReaction
    case comment
    case offTopic
    case unclear
}

enum TeachingMove: String, Codable, Equatable {
    case praise
    case giveHint
    case revealAnswer
    case repeatQuestion
    case answerChildQuestion
    case comfort
    case continueStory
}

struct InkyduTurnPlan: Codable, Equatable {
    let spokenReply: String
    // Same content as `spokenReply`, split into the individually-approved pieces
    // that make it up. `spokenReply` itself is sometimes an on-the-fly
    // concatenation of two separately-approved lines (e.g.
    // AITeacherService.incorrectAnswerReply's "{prefix} {hint}") that was never
    // itself rendered as one pre-rendered Sarah audio asset — the exact,
    // physically-observed cause of a wrong fallback-choice answer falling back to
    // on-device AVSpeechSynthesizer (Apple/Samantha voice) instead of Sarah.
    // NarrationManager.speakSequence(_:) plays these one at a time so each piece
    // individually resolves its own pre-rendered file. Defaults to `[spokenReply]`
    // when there's nothing to split.
    let narrationSegments: [String]
    let childIntent: ChildIntent
    let teachingMove: TeachingMove
    let isCorrect: Bool
    let shouldAdvance: Bool
    let shouldRepeatPage: Bool
    let wantsFollowUpQuestion: Bool
    let followUpQuestion: String?
    let notablePreference: String?
    // Raw engine classification, carried along for the developer debug overlay only
    // (ContentView.DebugOverlayView) — never read by any child-facing logic or UI.
    let debugIntent: String?
    let debugConfidence: String?
    let debugSafety: String?

    static func fallback(
        spokenReply: String,
        narrationSegments: [String]? = nil,
        childIntent: ChildIntent = .comment,
        teachingMove: TeachingMove = .continueStory,
        isCorrect: Bool = false,
        shouldAdvance: Bool = false,
        shouldRepeatPage: Bool = false,
        wantsFollowUpQuestion: Bool = false,
        followUpQuestion: String? = nil,
        notablePreference: String? = nil,
        debugIntent: String? = nil,
        debugConfidence: String? = nil,
        debugSafety: String? = nil
    ) -> InkyduTurnPlan {
        InkyduTurnPlan(
            spokenReply: spokenReply,
            narrationSegments: narrationSegments ?? [spokenReply],
            childIntent: childIntent,
            teachingMove: teachingMove,
            isCorrect: isCorrect,
            shouldAdvance: shouldAdvance,
            shouldRepeatPage: shouldRepeatPage,
            wantsFollowUpQuestion: wantsFollowUpQuestion,
            followUpQuestion: followUpQuestion,
            notablePreference: notablePreference,
            debugIntent: debugIntent,
            debugConfidence: debugConfidence,
            debugSafety: debugSafety
        )
    }
}

/// Session metadata deliberately cannot encode or retain a child's words.
struct StorySessionProfile: Equatable {
    var lastIntent: ChildIntent?
    var lastAnswerWasCorrect: Bool?

    mutating func record(plan: InkyduTurnPlan) {
        lastIntent = plan.childIntent
        lastAnswerWasCorrect = plan.isCorrect
    }
}
