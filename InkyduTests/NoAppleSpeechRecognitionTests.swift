import XCTest
@testable import Inkydu

/// Regression coverage for final-ask-inkydu-flow #4: the online demo must not use Apple
/// speech recognition as its conversational engine. ElevenLabs is the only live
/// speech-input system in production.
final class NoAppleSpeechRecognitionTests: XCTestCase {
    // If Speech.framework were ever linked back into the app (even indirectly, without
    // any file directly `import Speech`), SFSpeechRecognizer would still be resolvable
    // as an Objective-C class at runtime. This is a real regression guard against the
    // framework coming back, not just a source-grep note in a PR description.
    func testProductionDoesNotUseSFSpeechRecognizer() {
        XCTAssertNil(NSClassFromString("SFSpeechRecognizer"))
        XCTAssertNil(NSClassFromString("SFSpeechAudioBufferRecognitionRequest"))
        XCTAssertNil(NSClassFromString("SFSpeechRecognitionTask"))
    }
}
