import Foundation

public struct StoryContentDocument: Codable, Sendable {
    public let pages: [StoryContentPage]
    // Story-wide context sent to the live conversation Agent (see
    // StoryConversationContext) so it can ground free-form answers without inventing
    // characters/vocabulary. Optional in the JSON schema — defaults to empty for any
    // story that hasn't been annotated yet, rather than requiring every story file to
    // be touched at once.
    public let characters: [String]
    public let vocabulary: [String]

    enum CodingKeys: String, CodingKey {
        case pages, characters, vocabulary
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pages = try container.decode([StoryContentPage].self, forKey: .pages)
        characters = try container.decodeIfPresent([String].self, forKey: .characters) ?? []
        vocabulary = try container.decodeIfPresent([String].self, forKey: .vocabulary) ?? []
    }

    public init(pages: [StoryContentPage], characters: [String] = [], vocabulary: [String] = []) {
        self.pages = pages
        self.characters = characters
        self.vocabulary = vocabulary
    }
}

public struct StoryContentPage: Codable, Identifiable, Equatable, Sendable {
    public let pageID: String
    public let narration: String
    public let imageName: String?
    public let interaction: StoryContentInteraction?
    public let hunt: HuntTarget?
    /// An approved observation/prediction beat, mutually exclusive with a quiz.
    public let comment: StoryComment?

    public var id: String { pageID }
    public var page_id: String { pageID }

    enum CodingKeys: String, CodingKey {
        case pageID = "page_id"
        case narration
        case imageName
        case interaction
        case hunt
        case comment
    }

    // creates a story page
    public init(
        pageID: String,
        narration: String,
        imageName: String? = nil,
        interaction: StoryContentInteraction? = nil,
        hunt: HuntTarget? = nil,
        comment: StoryComment? = nil
    ) {
        self.pageID = pageID
        self.narration = narration
        self.imageName = imageName
        self.interaction = interaction
        self.hunt = hunt
        self.comment = comment
    }
}

/// Fixed scene content identifiers; story files cannot supply arbitrary replies.
public enum StoryComment: String, Codable, CaseIterable, Sendable {
    case bunnyfieldCover, bunnyfieldMissing, bunnyfieldCalm, bunnyfieldUpset
    case bunnyfieldPrediction, bunnyfieldSand, bunnyfieldResolution

    public var templateKey: TemplateKey {
        let slot: TemplateSlot
        switch self {
        case .bunnyfieldCover: slot = .bunnyfieldCover
        case .bunnyfieldMissing: slot = .bunnyfieldMissing
        case .bunnyfieldCalm: slot = .bunnyfieldCalm
        case .bunnyfieldUpset: slot = .bunnyfieldUpset
        case .bunnyfieldPrediction: slot = .bunnyfieldPrediction
        case .bunnyfieldSand: slot = .bunnyfieldSand
        case .bunnyfieldResolution: slot = .bunnyfieldResolution
        }
        let move: TeacherMoveID = [.bunnyfieldMissing, .bunnyfieldPrediction].contains(self)
            ? .predictionMove : .comprehensionMove
        return TemplateKey(move: move, context: .slot(slot))
    }
}

public struct StoryContentInteraction: Codable, Equatable, Sendable {
    public let prompt: String
    public let expectedAnswer: String?
    public let answerAliases: [String]
    public let choices: [String]
    public let hint: String?
    public let answerReveal: String?
    public let allowFreeResponse: Bool
    public let autoListen: Bool

    // creates an interaction config
    public init(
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
