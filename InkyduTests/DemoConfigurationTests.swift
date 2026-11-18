import XCTest
import InkyduEngine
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

    func testReleaseRequiresPrivateConnectionAndDebugUsesEnrollmentWhenPresent() async {
        #if DEBUG
        if BackendCredentialStore.read() != nil {
            XCTAssertEqual(ElevenLabsConnectionMode.current, .privateSignedURL)
            return
        }
        switch ElevenLabsConnectionMode.current {
        case .publicAgent(let agentID):
            XCTAssertEqual(agentID, InkyduDemoConfiguration.elevenLabsAgentID)
        case .privateSignedURL:
            XCTFail("expected .publicAgent as the active mode for this demo build")
        }
        #else
        XCTAssertEqual(ElevenLabsConnectionMode.current, .privateSignedURL)
        #endif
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

@MainActor
final class InkyduGuideTests: XCTestCase {
    private func makeModel() -> (StoryExperienceViewModel, FakeLiveConversationProvider, NarrationManager) {
        let provider = FakeLiveConversationProvider()
        let narration = NarrationManager(playbackMode: .simulated)
        let model = StoryExperienceViewModel(liveConversationProvider: provider,
            childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(),
            narrationManager: narration)
        return (model, provider, narration)
    }

    func testEveryNavigationGuideUsesApprovedContextAndNeverOpensMicrophone() async {
        for context in InkyduGuideContext.allCases {
            let (model, provider, narration) = makeModel()
            switch context {
            case .launch: break
            case .library, .connection: model.openLibrary()
            case .end: model.appStage = .end
            }
            model.tapGuide(context)
            await waitUntil { !narration.spokenTexts.isEmpty }
            let expected = Set(TemplateLibrary.standard.allLines.filter {
                $0.id.key == context.templateKey
            }.map(\.text))
            XCTAssertFalse(narration.spokenTexts.isEmpty)
            XCTAssertTrue(narration.spokenTexts.allSatisfy(expected.contains))
            XCTAssertEqual(provider.prepareCallCount, 0)
            XCTAssertEqual(provider.beginChildTurnCallCount, 0)
            model.stopGuide()
        }
    }

    func testGuideTapAgainStopsSpeaking() async {
        let (model, _, narration) = makeModel()
        model.tapGuide(.launch)
        await waitUntil { narration.isSpeaking }
        XCTAssertTrue(narration.isSpeaking)
        model.tapGuide(.launch)
        XCTAssertFalse(narration.isSpeaking)
    }

    func testNavigationCancelsQueuedGuideBeforeBookOpens() async {
        let (model, provider, narration) = makeModel()
        model.tapGuide(.launch)
        model.startBook(named: "story2")
        await waitUntil(timeout: 0.3) { !narration.spokenTexts.isEmpty }
        XCTAssertTrue(narration.spokenTexts.isEmpty)
        XCTAssertEqual(model.appStage, .story)
        XCTAssertEqual(provider.prepareCallCount, 0)
        model.returnToLibrary()
    }

    func testNavigationGuideCannotInterruptStoryFlow() async {
        let (model, provider, narration) = makeModel()
        model.startBook(named: "story2")
        model.tapGuide(.library)
        await waitUntil(timeout: 0.3) { !narration.spokenTexts.isEmpty }
        XCTAssertTrue(narration.spokenTexts.isEmpty)
        XCTAssertEqual(provider.beginChildTurnCallCount, 0)
        XCTAssertTrue(model.showReadyPopup)
        model.returnToLibrary()
    }
}
