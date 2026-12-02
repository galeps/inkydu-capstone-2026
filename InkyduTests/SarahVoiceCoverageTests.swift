import XCTest
@testable import Inkydu
import InkyduEngine

// Deterministic coverage for the physically-observed "wrong fallback-choice answer
// speaks in Samantha/Apple's voice instead of Sarah" bug. Root cause: AITeacherService
// (then TeacherResponses.responseIncorrectAnswer, unused) concatenated two
// separately-approved template lines ("{prefix} {hint}") into a string that was never
// itself pre-rendered as one Sarah audio asset — NarrationManager's exact-hash lookup
// then had nothing to match and fell back to on-device AVSpeechSynthesizer. Fixed by
// InkyduTurnPlan.narrationSegments + NarrationManager.speakSequence(_:), which speak
// each already-approved piece separately instead of the combined string. These tests
// never touch InkyduEngine's own grading logic — only whether the deterministic pieces
// it already selected resolve to Sarah audio.
//
// Deliberately never waits for a full clip to finish playing (a real, documented CI-hang
// risk in this suite already — see ci.yml's comment on the disabled InkyduTests step).
// `NarrationManager.speak(_:)` sets `lastPlaybackUsedLocalFallback` synchronously the
// moment it decides whether a pre-rendered file loaded, before any real playback
// duration elapses — so waiting for `narrationManager.isSpeaking` to flip `true` (which
// happens immediately) is enough to observe the outcome.
@MainActor
final class SarahVoiceCoverageTests: XCTestCase {
    private func resolvesSarahAudio(_ text: String) -> Bool {
        NarrationManager.hasPrerenderedAudio(for: text)
    }

    private func makeViewModel(shouldThrowOnPrepare: Bool = false) -> (StoryExperienceViewModel, FakeLiveConversationProvider) {
        let fake = FakeLiveConversationProvider()
        fake.shouldThrowOnPrepare = shouldThrowOnPrepare
        let viewModel = StoryExperienceViewModel(liveConversationProvider: fake, childTurnPolicy: .forTesting, audioHardware: FakeAudioHardwareController(), narrationManager: NarrationManager(playbackMode: .simulated))
        viewModel.startBook(named: "story2")
        viewModel.debugJumpToPage(id: "2")
        return (viewModel, fake)
    }

    // story2 page "2": expectedAnswer "a cottage", choices ["a cottage", "a river"],
    // hint "It was cozy and had a door." — a wrong answer on the first attempt is the
    // exact confidence tier (.c2Adequate) that reaches AITeacherService.incorrectAnswerReply.
    func testWrongFallbackChoiceResolvesSarahAsset() async {
        let (viewModel, _) = makeViewModel()
        viewModel.selectFallbackChoice("a river")

        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(
            viewModel.lastNarrationUsedLocalFallback,
            "a wrong fallback-choice answer must speak in Sarah's voice, not fall back to on-device synthesis"
        )
    }

    func testCorrectFallbackChoiceResolvesSarahAsset() async {
        let (viewModel, _) = makeViewModel()
        viewModel.selectFallbackChoice("a cottage")

        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback)
    }

    func testIncorrectSpokenFeedbackResolvesSarahAsset() async {
        let (viewModel, fake) = makeViewModel()
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 2.0) { fake.beginChildTurnCallCount > 0 }
        fake.simulateUserTranscript("a river")

        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback)
    }

    func testCorrectSpokenFeedbackResolvesSarahAsset() async {
        let (viewModel, fake) = makeViewModel()
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        await waitUntil(timeout: 2.0) { fake.beginChildTurnCallCount > 0 }
        fake.simulateUserTranscript("a cottage")

        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback)
    }

    // First genuine silence on a listening attempt — a gentle "still listening" retry,
    // never implying anything went wrong.
    func testRetryFeedbackResolvesSarahAsset() async {
        let (viewModel, _) = makeViewModel()
        let page = viewModel.currentPage!

        viewModel.beginListening(for: page)
        // No transcript ever arrives — the genuine-silence path fires once
        // ChildTurnPolicy.forTesting's short safety ceiling elapses, speaking
        // TeacherResponses.responsePatientRetry().
        await waitUntil(timeout: 3.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback)
    }

    // Second consecutive genuine silence shows fallback choices instead of retrying —
    // a distinct line from the first retry. Checked via the static audit
    // (testAllReachableTeacherResponsesHaveSarahAudio already covers
    // responseSpeechUnclear()) plus this direct resolution check, without needing to
    // wait through two real silence-timeout rounds end to end.
    func testSilenceFeedbackResolvesSarahAsset() async {
        XCTAssertTrue(resolvesSarahAudio(TeacherResponses.responseSpeechUnclear()))
    }

    // Ask Inkydu's offline preflight and its general connection-failure path both speak
    // the same TeacherResponses.responseConnectionTrouble() line — verified directly
    // against the exact resolver NarrationManager itself uses, no network state needed.
    func testOfflineFeedbackResolvesSarahAsset() async {
        XCTAssertTrue(resolvesSarahAudio(TeacherResponses.responseConnectionTrouble()))
    }

    func testConnectionTroubleFeedbackResolvesSarahAsset() async {
        let (viewModel, _) = makeViewModel(shouldThrowOnPrepare: true)
        viewModel.tapAskInkydu()

        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }

        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback)
    }

    // The comprehensive audit: every line InkyduEngine's TemplateLibrary could ever
    // select, plus every story JSON's own narration/prompt/hint/answerReveal text, must
    // resolve to a bundled Sarah audio file. Fails automatically if a new reachable
    // line is ever added without a matching pre-rendered asset (run
    // scripts/render-narration.py to generate it).
    func testEveryReachableLineHasAudioOrAnExplicitPendingRecording() async throws {
        let pendingURL = try XCTUnwrap(Bundle.main.url(forResource: "pending", withExtension: "json", subdirectory: "NarrationAudio"))
        let pending = try JSONSerialization.jsonObject(with: Data(contentsOf: pendingURL)) as! [[String: String]]
        let pendingKeys = Set(pending.compactMap { $0["key"] })
        let approvedKeys = Set(TemplateLibrary.standard.allLines.map { NarrationManager.prerenderedAudioKey(for: $0.text) })
        XCTAssertTrue(pendingKeys.isSubset(of: approvedKeys), "pending entries must be approved template lines")
        var missing: [String] = []

        for approvedLine in TemplateLibrary.standard.allLines {
            if !resolvesSarahAudio(approvedLine.text),
               !pendingKeys.contains(NarrationManager.prerenderedAudioKey(for: approvedLine.text)) {
                missing.append(approvedLine.text)
            }
        }

        for pack in StoryCatalog.packs {
            for page in pack.document.pages {
                if !resolvesSarahAudio(page.narration) { missing.append(page.narration) }
                guard let interaction = page.interaction else { continue }
                for value in [interaction.prompt, interaction.hint, interaction.answerReveal].compactMap({ $0 }) {
                    if !value.isEmpty, !resolvesSarahAudio(value) { missing.append(value) }
                }
            }
        }

        XCTAssertTrue(
            missing.isEmpty,
            "\(missing.count) reachable line(s) have no pre-rendered Sarah audio and will fall back to Apple TTS: \(missing.prefix(5))"
        )
    }

    // End-to-end: a full wrong-then-correct structured-interaction round trip must
    // never once fall back to Apple TTS during ordinary demo usage. Waits for the
    // wrong answer's full feedback (both narrationSegments) to finish before firing
    // the second choice — bounded by a generous timeout, same pattern
    // FallbackChoiceTests already uses for a real page-advance round trip.
    func testNormalStructuredInteractionNeverRequiresAppleTTS() async {
        let (viewModel, _) = makeViewModel()

        viewModel.selectFallbackChoice("a river")
        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }
        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback, "wrong answer used Apple TTS")
        await waitUntil(timeout: 8.0) { !viewModel.narrationManager.isSpeaking }

        viewModel.selectFallbackChoice("a cottage")
        await waitUntil(timeout: 4.0) { viewModel.narrationManager.isSpeaking }
        XCTAssertFalse(viewModel.lastNarrationUsedLocalFallback, "correct answer used Apple TTS")
    }
}
