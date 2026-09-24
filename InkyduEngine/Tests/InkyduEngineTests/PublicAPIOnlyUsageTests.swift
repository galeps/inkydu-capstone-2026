import XCTest
import InkyduEngine

/// Deliberately plain `import InkyduEngine` (no `@testable`) — every other test file in
/// this target could use `@testable`, but this one exists specifically to prove the
/// public API surface (`classify`/`selectResponse`/`line`) is sufficient to drive the
/// engine end to end, without ever needing `ApprovedLine`'s internal initializer. The
/// actual "you can't construct one from outside" guarantee is a compile-time property
/// (there is no public initializer to call) rather than something an XCTest assertion can
/// exercise directly -- this file demonstrates the public surface is complete instead.
final class PublicAPIOnlyUsageTests: XCTestCase {
    func testEndToEndClassifyAndSelectResponseUsingOnlyPublicAPI() {
        let engine = InkyduEngine()

        let classification = engine.classify(transcript: "why did the pig run away")
        XCTAssertEqual(classification.intent, .askQuestion)

        let context = TurnContext(
            intent: classification.intent,
            confidence: classification.confidence,
            safety: classification.safety,
            topicHint: classification.topicHint
        )
        var rng = SeededGenerator(seed: 99)
        let line = engine.selectResponse(for: context, rng: &rng)
        XCTAssertFalse(line.text.isEmpty)
    }

    func testDirectLineLookupUsingOnlyPublicAPI() {
        let engine = InkyduEngine()
        var rng = SeededGenerator(seed: 3)
        let line = engine.line(for: TemplateKey(move: .sessionEnd, context: .slot(.storyFinished)), rng: &rng)
        XCTAssertFalse(line.text.isEmpty)
        XCTAssertEqual(line.id.key.move, .sessionEnd)
    }

    func testConvenienceOverloadsWithoutExplicitRNGWork() {
        let engine = InkyduEngine()
        let line = engine.line(for: TemplateKey(move: .readingMove, context: .slot(.readyToRead)))
        XCTAssertFalse(line.text.isEmpty)

        let context = TurnContext(intent: .unclear, confidence: .c0Unclear, safety: .s0Normal)
        let response = engine.selectResponse(for: context)
        XCTAssertFalse(response.text.isEmpty)
    }
}
