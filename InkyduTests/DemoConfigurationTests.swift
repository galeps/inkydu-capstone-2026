import XCTest
@testable import Inkydu

final class DemoConfigurationTests: XCTestCase {
    // The one client-side ElevenLabs configuration value must be an agent ID, never
    // anything shaped like an API key — this is the automated check that "no API key
    // exists client-side" actually holds, not just a claim in a doc.
    func testPublicAgentIDIsConfiguredAndNotAnAPIKeyShape() {
        let agentID = InkyduDemoConfiguration.elevenLabsAgentID

        XCTAssertFalse(agentID.isEmpty)
        XCTAssertTrue(agentID.hasPrefix("agent_"), "expected an agent ID, got: \(agentID)")
        XCTAssertFalse(agentID.hasPrefix("sk_"))
        XCTAssertFalse(agentID.hasPrefix("sk-"))
        XCTAssertFalse(agentID.contains("xi-api-key"))
    }

    func testActiveConnectionModeIsPublicAgentForThisDemoBuild() {
        switch ElevenLabsConnectionMode.current {
        case .publicAgent(let agentID):
            XCTAssertEqual(agentID, InkyduDemoConfiguration.elevenLabsAgentID)
        case .privateSignedURL:
            XCTFail("expected .publicAgent as the active mode for this demo build")
        }
    }

    func testLibraryShowsExactlyTheThreeRequiredStories() {
        let availableTitles = Set(StoryCatalog.entries.filter(\.isAvailable).map(\.title))

        XCTAssertEqual(availableTitles, [
            "Bunnyfield VS McFluff",
            "Goldilocks and the Three Bears",
            "It's Mountain Music to My Ears"
        ])
    }

    func testIncompleteStoriesAreNotMarkedAvailable() {
        let unavailableIDs = Set(StoryCatalog.entries.filter { !$0.isAvailable }.map(\.id))
        XCTAssertEqual(unavailableIDs, ["story3", "story4", "story5", "story6"])
    }
}
