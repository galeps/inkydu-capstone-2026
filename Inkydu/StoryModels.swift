import Foundation

struct StoryDocument: Codable {
    let pages: [StoryPage]
    // Story-wide context sent to the live conversation Agent (see
    // StoryConversationContext) so it can ground free-form answers without inventing
    // characters/vocabulary. Optional in the JSON schema — defaults to empty for any
    // story that hasn't been annotated yet, rather than requiring every story file to
    // be touched at once.
    let characters: [String]
    let vocabulary: [String]

    enum CodingKeys: String, CodingKey {
        case pages, characters, vocabulary
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pages = try container.decode([StoryPage].self, forKey: .pages)
        characters = try container.decodeIfPresent([String].self, forKey: .characters) ?? []
        vocabulary = try container.decodeIfPresent([String].self, forKey: .vocabulary) ?? []
    }

    init(pages: [StoryPage], characters: [String] = [], vocabulary: [String] = []) {
        self.pages = pages
        self.characters = characters
        self.vocabulary = vocabulary
    }
}

struct StoryPage: Codable, Identifiable, Equatable {
    let pageID: String
    let narration: String
    let imageName: String?
    let interaction: StoryInteraction?

    var id: String { pageID }
    var page_id: String { pageID }

    enum CodingKeys: String, CodingKey {
        case pageID = "page_id"
        case narration
        case imageName
        case interaction
    }

    // creates a story page
    init(
        pageID: String,
        narration: String,
        imageName: String? = nil,
        interaction: StoryInteraction? = nil
    ) {
        self.pageID = pageID
        self.narration = narration
        self.imageName = imageName
        self.interaction = interaction
    }
}

struct StoryInteraction: Codable, Equatable {
    let prompt: String
    let expectedAnswer: String?
    let answerAliases: [String]
    let choices: [String]
    let hint: String?
    let answerReveal: String?
    let allowFreeResponse: Bool
    let autoListen: Bool

    // creates an interaction config
    init(
        prompt: String,
        expectedAnswer: String? = nil,
        answerAliases: [String] = [],
        choices: [String] = [],
        hint: String? = nil,
        answerReveal: String? = nil,
        allowFreeResponse: Bool = false,
        autoListen: Bool = true
    ) {
        self.prompt = prompt
        self.expectedAnswer = expectedAnswer
        self.answerAliases = answerAliases
        self.choices = choices
        self.hint = hint
        self.answerReveal = answerReveal
        self.allowFreeResponse = allowFreeResponse
        self.autoListen = autoListen
    }
}

enum StoryInteractionFactory {
    // Returns the page's own interaction, straight from story data. This used to fall
    // back to a hardcoded switch-case duplicating Bunnyfield's 5 interactions by page
    // number when `page.interaction` was nil (docs/GAP_ANALYSIS.md Gap #8: two sources
    // of truth for the same content). That was always tech debt; with a second story
    // now in the catalog (docs/ROADMAP.md P4-lite — see StoryCatalog.swift) it became an
    // active correctness bug: any other story's page 2/5/9/11/12 would have silently
    // gotten Bunnyfield's questions injected onto it if it happened to omit its own
    // `interaction` on those exact page numbers. Every story's JSON must now supply its
    // own `interaction` inline for every page that needs one — story.json already does;
    // so does story2.json.
    static func resolvedInteraction(for page: StoryPage) -> StoryInteraction? {
        page.interaction
    }
}
