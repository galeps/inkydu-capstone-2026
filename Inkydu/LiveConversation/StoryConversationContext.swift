import Foundation

/// The minimum story context sent to the ElevenLabs Agent — never the whole story, and
/// never any child personal data. Sent once at conversation start and again (via a
/// non-interrupting contextual update, not a spoken turn) whenever the page changes
/// while a conversation is connected.
struct StoryConversationContext: Equatable {
    enum InteractionMode: String {
        case freeStoryQuestion = "free_story_question"
        case scheduledComprehension = "scheduled_comprehension"
        case storyComment = "story_comment"
    }

    let storyTitle: String
    let storyID: String
    let pageNumber: Int
    let currentNarration: String
    let currentPrompt: String?
    let approvedCharacters: [String]
    let vocabularyTerms: [String]
    let expectedAnswer: String?
    let acceptedAliases: [String]
    let interactionMode: InteractionMode
    // Narration from page 1 through the current page ONLY — never anything after it
    // (final-ask-inkydu-flow #11/#12). Built by StorySoFarContextBuilder. Defaults to
    // empty so existing call sites/tests that only care about the current page don't
    // need updating.
    let storySoFar: String

    init(
        storyTitle: String,
        storyID: String,
        pageNumber: Int,
        currentNarration: String,
        currentPrompt: String?,
        approvedCharacters: [String],
        vocabularyTerms: [String],
        expectedAnswer: String?,
        acceptedAliases: [String],
        interactionMode: InteractionMode,
        storySoFar: String = ""
    ) {
        self.storyTitle = storyTitle
        self.storyID = storyID
        self.pageNumber = pageNumber
        self.currentNarration = currentNarration
        self.currentPrompt = currentPrompt
        self.approvedCharacters = approvedCharacters
        self.vocabularyTerms = vocabularyTerms
        self.expectedAnswer = expectedAnswer
        self.acceptedAliases = acceptedAliases
        self.interactionMode = interactionMode
        self.storySoFar = storySoFar
    }

    /// The ElevenLabs Swift SDK's confirmed `updateContext(_:)` API takes a single
    /// free-text string, not a structured key/value payload — this formats the context
    /// as a clearly-labeled block the Agent's system prompt already tells it how to use
    /// ("Only use those supplied facts when answering story-specific questions").
    var formattedForAgent: String {
        var lines = [
            "CURRENT STORY STATE UPDATE:",
            "Story: \(storyTitle)",
            "Page: \(pageNumber)",
            "Current story text: \(currentNarration)"
        ]

        if !storySoFar.isEmpty {
            lines.append("STORY SO FAR (everything the child has heard, page 1 through the current page):")
            lines.append(storySoFar)
            lines.append("The child has NOT heard anything after the current page yet. If asked about something not in STORY SO FAR — even if you already know this story — say warmly that we haven't gotten there yet and invite them to keep reading. Never reveal or hint at events beyond STORY SO FAR.")
        }

        if let currentPrompt, !currentPrompt.isEmpty {
            lines.append("Current story prompt: \(currentPrompt)")
        }
        if !approvedCharacters.isEmpty {
            lines.append("Characters in this story: \(approvedCharacters.joined(separator: ", "))")
        }
        if !vocabularyTerms.isEmpty {
            lines.append("Vocabulary terms in this story: \(vocabularyTerms.joined(separator: ", "))")
        }
        if let expectedAnswer, !expectedAnswer.isEmpty {
            var expectedLine = "The current question's expected answer is \"\(expectedAnswer)\""
            if !acceptedAliases.isEmpty {
                expectedLine += " (also accepted: \(acceptedAliases.joined(separator: ", ")))"
            }
            lines.append(expectedLine + ". Do not grade or confirm answers yourself — that is handled locally.")
        }
        lines.append("interaction_mode: \(interactionMode.rawValue)")
        lines.append("Only use these facts when answering story-specific questions. Do not invent characters or events not listed here, and never claim to control which page is shown.")

        return lines.joined(separator: "\n")
    }
}
