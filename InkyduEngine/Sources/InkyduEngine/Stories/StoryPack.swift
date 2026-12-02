import Foundation

/// Coordinates refer to the entire uncropped illustration, independent of device.
public struct HuntTarget: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let radius: Double

    public init(x: Double, y: Double, radius: Double) {
        self.x = x; self.y = y; self.radius = radius
    }

    public func contains(x: Double, y: Double) -> Bool {
        hypot(x - self.x, y - self.y) <= radius
    }
}

public struct StoryPackManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let id: String
    public let title: String
    public let contentFile: String
    public let coverImageName: String
    public let isAvailable: Bool
    public let sortOrder: Int
    public let speechReplacements: [String: String]
    public let huntTargets: [String: HuntTarget]
}

public struct StoryPack: Sendable {
    public let manifest: StoryPackManifest
    public let document: StoryContentDocument

    public enum ValidationError: Error, Equatable {
        case unsupportedVersion, invalidManifest, emptyStory, duplicatePageID
        case invalidPage, invalidInteraction, invalidHuntTarget
    }

    public init(manifestData: Data, contentData: Data) throws {
        let manifest = try JSONDecoder().decode(StoryPackManifest.self, from: manifestData)
        guard manifest.schemaVersion == 1 else { throw ValidationError.unsupportedVersion }
        guard Self.isSafeRelativePath(manifest.id),
              !manifest.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              Self.isSafeRelativePath(manifest.coverImageName),
              Self.isSafeRelativePath(manifest.contentFile),
              manifest.speechReplacements.keys.allSatisfy({ !$0.isEmpty }) else {
            throw ValidationError.invalidManifest
        }
        let decoded = try JSONDecoder().decode(StoryContentDocument.self, from: contentData)
        guard !decoded.pages.isEmpty else { throw ValidationError.emptyStory }
        guard Set(decoded.pages.map(\.id)).count == decoded.pages.count else {
            throw ValidationError.duplicatePageID
        }
        guard Set(manifest.huntTargets.keys).isSubset(of: Set(decoded.pages.map(\.id))) else {
            throw ValidationError.invalidHuntTarget
        }
        for page in decoded.pages {
            guard Self.isSafeRelativePath(page.id),
                  !page.narration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  page.imageName.map(Self.isSafeRelativePath) == true else { throw ValidationError.invalidPage }
            if let interaction = page.interaction {
                guard page.comment == nil else { throw ValidationError.invalidInteraction }
                let choices = interaction.choices.map(TextNormalizer.normalize)
                guard !interaction.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      interaction.allowFreeResponse || interaction.expectedAnswer?
                        .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
                      choices.allSatisfy({ !$0.isEmpty }), Set(choices).count == choices.count else {
                    throw ValidationError.invalidInteraction
                }
            }
            for target in [manifest.huntTargets[page.id], page.hunt].compactMap({ $0 }) {
                guard target.x.isFinite, target.y.isFinite, target.radius.isFinite,
                      (0...1).contains(target.x), (0...1).contains(target.y),
                      (0.02...0.4).contains(target.radius) else { throw ValidationError.invalidHuntTarget }
            }
        }
        self.manifest = manifest
        document = StoryContentDocument(pages: decoded.pages.map { page in
            StoryContentPage(pageID: page.id, narration: page.narration, imageName: page.imageName,
                      interaction: page.interaction, hunt: manifest.huntTargets[page.id] ?? page.hunt,
                      comment: page.comment)
        }, characters: decoded.characters, vocabulary: decoded.vocabulary)
    }

    public static func isSafeRelativePath(_ value: String) -> Bool {
        !value.isEmpty && !value.hasPrefix("/") && !value.contains("\\")
            && value.split(separator: "/", omittingEmptySubsequences: false)
                .allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
    }
}
