// This file used to hold all the phrases Inkydu is allowed to say directly, as static
// string arrays. Those arrays now live in InkyduEngine's TemplateLibrary (see
// docs/ARCHITECTURE.md § Content porting). This file is now a thin shim: every function
// below keeps its original name/signature so the ~20 call sites in
// StoryExperienceViewModel.swift compile unchanged, but each body is a one-line
// delegation to InkyduEngine. Real deletion of this file happens in P2/P3 once those call
// sites are rewritten against the FSM directly.
import Foundation
import InkyduEngine

enum InkyduGuideContext: CaseIterable {
    case launch, library, connection, end

    var templateKey: TemplateKey {
        switch self {
        case .launch: return TemplateKey(move: .readingMove, context: .slot(.launchGuide))
        case .library: return TemplateKey(move: .readingMove, context: .slot(.libraryPrompt))
        case .connection: return TemplateKey(move: .clarifyMove, context: .slot(.connectionGuide))
        case .end: return TemplateKey(move: .sessionEnd, context: .slot(.endGuide))
        }
    }
}

struct TeacherResponses {
    private static let engine = InkyduEngine()

    static func responseReadyToRead() -> String {
        line(.readingMove, .slot(.readyToRead))
    }

    static func responseLibraryPrompt() -> String {
        line(.readingMove, .slot(.libraryPrompt))
    }

    static func responseBookUnavailable() -> String {
        line(.readingMove, .slot(.bookUnavailable))
    }

    static func responseStoryFinished() -> String {
        line(.sessionEnd, .slot(.storyFinished))
    }

    static func responseListeningPrompt() -> String {
        line(.clarifyMove, .slot(.listeningPrompt))
    }

    static func responseHandsFreePrompt() -> String {
        line(.clarifyMove, .slot(.handsFreePrompt))
    }

    static func responseMutedPrompt() -> String {
        line(.clarifyMove, .slot(.muted))
    }

    static func responseThinking() -> String {
        line(.clarifyMove, .slot(.thinking))
    }

    static func responseSpeechUnclear() -> String {
        line(.clarifyMove, .slot(.speechUnclear))
    }

    // First genuine silence only — gentle, no implication anything went wrong. A second
    // silent attempt shows fallback choices instead of speaking again (see
    // StoryExperienceViewModel.handleUnavailableListening).
    static func responsePatientRetry() -> String {
        line(.clarifyMove, .slot(.patientRetry))
    }

    // Connection/Agent failure — never implies the child did anything wrong.
    static func responseConnectionTrouble() -> String {
        line(.clarifyMove, .slot(.connectionTrouble))
    }

    static func responseComfort() -> String {
        line(.affirmationMove, .slot(.comfort))
    }

    // Incorrect
    static func responseIncorrectAnswer(hint: String?) -> String {
        let prefix = line(.clarifyMove, .slot(.incorrectAnswerPrefix))
        let cleanedHint = hint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !cleanedHint.isEmpty else {
            return prefix
        }

        return "\(prefix) \(cleanedHint)"
    }

    //  Correct
    static func responseCorrectAnswer(for expectedAnswer: String?) -> String {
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

    static func responseRevealAnswer() -> String {
        line(.redirectMove, .slot(.revealAnswer))
    }

    static func responseReplayRequest() -> String {
        line(.readingMove, .slot(.replayRequest))
    }

    static func responseNextPage() -> String {
        line(.readingMove, .slot(.nextPage))
    }

    static func responseOinky() -> String {
        line(.redirectMove, .topic(.pig))
    }

    static func responseBunny() -> String {
        line(.redirectMove, .topic(.bunny))
    }

    static func responseCarrotsStory() -> String {
        line(.redirectMove, .topic(.carrots))
    }

    static func responseBillyBob() -> String {
        line(.redirectMove, .topic(.billyBob))
    }

    static func responseFriendsStory() -> String {
        line(.redirectMove, .topic(.friends))
    }

    static func responseLoudStory() -> String {
        line(.redirectMove, .topic(.loud))
    }

    static func responseKindness() -> String {
        line(.redirectMove, .topic(.kindness))
    }

    static func responseFunny() -> String {
        line(.redirectMove, .topic(.funny))
    }

    static func responseSad() -> String {
        line(.redirectMove, .topic(.sad))
    }

    static func responseWhy() -> String {
        line(.redirectMove, .topic(.why))
    }

    static func responseFavoritePart() -> String {
        line(.redirectMove, .topic(.favoritePart))
    }

    static func responseQuestionRedirect() -> String {
        line(.redirectMove, .slot(.questionRedirect))
    }

    static func responseGenericConversation() -> String {
        line(.redirectMove, .slot(.genericRedirect))
    }

    private static func line(_ move: TeacherMoveID, _ context: TemplateContext) -> String {
        engine.line(for: TemplateKey(move: move, context: context)).text
    }
}
