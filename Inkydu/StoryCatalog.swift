import Foundation
import InkyduEngine
import UIKit

struct StoryCatalogEntry: Identifiable, Equatable {
    let id: String
    let title: String
    let storyFileName: String
    let coverImageName: String
    let isAvailable: Bool
}

enum StoryCatalog {
    /// Folder resources are copied recursively. New packs require content and assets,
    /// never a new Swift switch branch or catalog entry.
    static let packs: [StoryPack] = loadPacks()
    static let entries: [StoryCatalogEntry] = packs.map { pack in
        let manifest = pack.manifest
        return StoryCatalogEntry(
            id: manifest.id, title: manifest.title, storyFileName: manifest.id,
            coverImageName: manifest.coverImageName,
            isAvailable: manifest.isAvailable && StoryArtwork.image(named: manifest.coverImageName) != nil
                && pack.document.pages.allSatisfy { StoryArtwork.image(named: $0.imageName ?? "") != nil }
        )
    }

    static func loadPacks(bundle: Bundle = .main) -> [StoryPack] {
        guard let root = bundle.url(forResource: "StoryPacks", withExtension: nil),
              let folders = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return [] }
        var seen: Set<String> = []
        return folders.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { folder -> StoryPack? in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("manifest.json")),
                  let manifest = try? JSONDecoder().decode(StoryPackManifest.self, from: data),
                  StoryPack.isSafeRelativePath(manifest.contentFile) else { return nil }
            let contentURL = folder.appendingPathComponent(manifest.contentFile)
            guard let content = try? Data(contentsOf: contentURL),
                  let pack = try? StoryPack(manifestData: data, contentData: content),
                  seen.insert(pack.manifest.id).inserted else { return nil }
            return pack
        }.sorted {
            ($0.manifest.sortOrder, $0.manifest.id) < ($1.manifest.sortOrder, $1.manifest.id)
        }
    }
}

/// Asset-catalog names continue to work; a new content-only pack can also ship
/// images at bundle-relative paths such as StoryPacks/my-book/page1.jpg.
enum StoryArtwork {
    static func image(named name: String, bundle: Bundle = .main) -> UIImage? {
        if let image = UIImage(named: name, in: bundle, compatibleWith: nil) { return image }
        guard StoryPack.isSafeRelativePath(name),
              let url = bundle.url(forResource: name, withExtension: nil) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}
