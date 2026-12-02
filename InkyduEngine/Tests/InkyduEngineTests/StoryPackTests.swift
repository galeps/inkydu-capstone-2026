import Foundation
import XCTest
@testable import InkyduEngine

final class StoryPackTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    private func fixture(id: String = "story", mutateManifest: (inout [String: Any]) -> Void = { _ in },
                         mutateContent: (inout [String: Any]) -> Void = { _ in }) throws -> StoryPack {
        let app = root.appendingPathComponent("Inkydu")
        var manifest = try JSONSerialization.jsonObject(with: Data(contentsOf:
            app.appendingPathComponent("StoryPacks/\(id)/manifest.json"))) as! [String: Any]
        var content = try JSONSerialization.jsonObject(with: Data(contentsOf:
            app.appendingPathComponent("StoryPacks/\(id)/content.json"))) as! [String: Any]
        mutateManifest(&manifest); mutateContent(&content)
        return try StoryPack(manifestData: JSONSerialization.data(withJSONObject: manifest),
                             contentData: JSONSerialization.data(withJSONObject: content))
    }

    func testEveryBundledStoryLoadsThroughManifest() throws {
        for id in ["story", "story2", "story3", "story4", "story5", "story6", "story7"] {
            let pack = try fixture(id: id)
            XCTAssertFalse(pack.document.pages.isEmpty)
            XCTAssertEqual(pack.manifest.id, id)
        }
        XCTAssertNotNil(try fixture().document.pages.first { $0.id == "9" }?.hunt)
    }

    func testBunnyfieldHasAllCommentBeatsAndOnlyVisuallyVerifiedHunts() throws {
        let pack = try fixture()
        XCTAssertEqual(pack.document.pages.count, 12)
        XCTAssertTrue(pack.document.pages.allSatisfy { $0.interaction != nil || $0.comment != nil })
        XCTAssertEqual(Set(pack.document.pages.filter { $0.hunt != nil }.map(\.id)),
                       ["4", "5", "6", "7", "8", "9", "12"])
        for comment in StoryComment.allCases {
            XCTAssertGreaterThanOrEqual(TemplateLibrary.standard.variants(for: comment.templateKey).count, 3)
        }
    }

    func testRejectsUnknownCommentsAndAmbiguousBeats() {
        XCTAssertThrowsError(try fixture(mutateContent: {
            var pages = $0["pages"] as! [[String: Any]]
            pages[0]["comment"] = "unapproved child-facing text"
            $0["pages"] = pages
        }))
        XCTAssertThrowsError(try fixture(mutateContent: {
            var pages = $0["pages"] as! [[String: Any]]
            pages[1]["comment"] = "bunnyfieldCover"
            $0["pages"] = pages
        }))
    }

    func testRejectsUnknownVersionAndTraversal() {
        XCTAssertThrowsError(try fixture(mutateManifest: { $0["schemaVersion"] = 2 }))
        for path in ["../story.json", "/story.json", "a/../story.json", "a\\story.json", "a//story.json"] {
            XCTAssertThrowsError(try fixture(mutateManifest: { $0["contentFile"] = path }))
        }
    }

    func testRejectsEmptyAndDuplicateScenes() {
        XCTAssertThrowsError(try fixture(mutateContent: { $0["pages"] = [] }))
        XCTAssertThrowsError(try fixture(mutateContent: {
            let pages = $0["pages"] as! [[String: Any]]
            $0["pages"] = [pages[0], pages[0]]
        }))
    }

    func testRejectsTargetsOutsideIllustrationOrUnknownPage() {
        XCTAssertThrowsError(try fixture(mutateManifest: {
            $0["huntTargets"] = ["9": ["x": 1.5, "y": 0.5, "radius": 0.1]]
        }))
        XCTAssertThrowsError(try fixture(mutateManifest: {
            $0["huntTargets"] = ["unknown": ["x": 0.5, "y": 0.5, "radius": 0.1]]
        }))
    }

    func testNewContentOnlyBookNeedsNoBookSpecificSwiftBranch() throws {
        let manifest: [String: Any] = ["schemaVersion": 1, "id": "new-example-book",
            "title": "A New Example", "contentFile": "content.json",
            "coverImageName": "StoryPacks/new-example-book/cover.jpg", "isAvailable": false,
            "sortOrder": 20, "speechReplacements": ["Example": "example"],
            "huntTargets": ["intro": ["x": 0.5, "y": 0.4, "radius": 0.1]]]
        let content: [String: Any] = ["pages": [["page_id": "intro",
            "narration": "An authored example story.", "imageName": "StoryPacks/new-example-book/intro.jpg"]]]
        let pack = try StoryPack(manifestData: JSONSerialization.data(withJSONObject: manifest),
                                 contentData: JSONSerialization.data(withJSONObject: content))
        XCTAssertEqual(pack.manifest.id, "new-example-book")
        XCTAssertEqual(pack.document.pages.first?.id, "intro")
        XCTAssertEqual(pack.document.pages.first?.hunt?.x, 0.5)
        XCTAssertEqual(pack.manifest.speechReplacements["Example"], "example")
        XCTAssertFalse(pack.manifest.isAvailable)
    }

    func testRejectsWhitespacePromptsAnswersAndEquivalentChoices() {
        for changes: [String: Any] in [["prompt": " \n"], ["expectedAnswer": " \t"],
                                      ["choices": ["Carrots", "carrots!"]], ["choices": [" "]]] {
            XCTAssertThrowsError(try fixture(mutateContent: {
                var pages = $0["pages"] as! [[String: Any]]
                var interaction = pages[1]["interaction"] as! [String: Any]
                interaction.merge(changes) { _, new in new }
                pages[1]["interaction"] = interaction
                $0["pages"] = pages
            }))
        }
    }

    func testRejectsUnsafeArtworkReferencesAndMaskedInvalidHunt() {
        XCTAssertThrowsError(try fixture(mutateManifest: { $0["coverImageName"] = "../outside.jpg" }))
        XCTAssertThrowsError(try fixture(mutateContent: {
            var pages = $0["pages"] as! [[String: Any]]
            pages[0]["imageName"] = "../outside.jpg"; $0["pages"] = pages
        }))
        XCTAssertThrowsError(try fixture(mutateContent: {
            var pages = $0["pages"] as! [[String: Any]]
            pages[8]["hunt"] = ["x": -1, "y": 0.5, "radius": 0.1]
            $0["pages"] = pages
        }))
    }
}
