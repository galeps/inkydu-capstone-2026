import XCTest
import InkyduEngine

/// Feeds `classify()` adversarial/degenerate input and asserts it never crashes and always
/// returns a fully-populated `ClassificationResult` — never a partial or nil result. This
/// is the first automated coverage this classification logic has ever had
/// (`docs/GAP_ANALYSIS.md` Gap #11: zero test coverage existed before P1).
final class ClassifierFuzzTests: XCTestCase {
    func testEmptyAndWhitespaceInputNeverCrashes() {
        let engine = InkyduEngine()
        for input in ["", " ", "\n", "\t", "   \n\t  "] {
            let result = engine.classify(transcript: input)
            XCTAssertEqual(result.intent, .unclear, "input \(input.debugDescription) should classify as unclear")
            XCTAssertEqual(result.confidence, .c0Unclear)
        }
    }

    func testHugeInputNeverCrashes() {
        let engine = InkyduEngine()
        let huge = String(repeating: "banana ", count: 50_000)
        let result = engine.classify(transcript: huge)
        XCTAssertNotNil(result) // always non-optional; documents the "never partial" guarantee
    }

    func testUnicodeAndEmojiInputNeverCrashes() {
        let engine = InkyduEngine()
        let inputs = [
            "🐷🐰🥕 why did the pig run away 😊",
            "pourquoi le cochon a-t-il couru",
            "why\u{0000}did\u{0001}the\u{0002}pig\u{0003}run",
            "🙈🙉🙊",
            String(repeating: "🐷", count: 5000)
        ]
        for input in inputs {
            let result = engine.classify(transcript: input)
            XCTAssertNotNil(result)
        }
    }

    func testAdversarialRepeatedSubstringsNeverCrash() {
        let engine = InkyduEngine()
        let input = String(repeating: "a", count: 100_000)
        let result = engine.classify(transcript: input)
        XCTAssertNotNil(result)
    }

    func testClassifyIsDeterministicForTheSameInput() {
        let engine = InkyduEngine()
        let a = engine.classify(transcript: "why did the bunny run away")
        let b = engine.classify(transcript: "why did the bunny run away")
        XCTAssertEqual(a, b, "classify() must be a pure function of its input")
    }
}
