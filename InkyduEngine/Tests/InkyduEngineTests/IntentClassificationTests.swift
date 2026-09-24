import XCTest
import InkyduEngine

/// Targeted coverage for each branch ported from `AITeacherService.fallbackPlan` — the
/// first real test coverage this logic has ever had (`docs/GAP_ANALYSIS.md` Gap #11).
final class IntentClassificationTests: XCTestCase {
    private let engine = InkyduEngine()

    func testRepeatRequest() {
        XCTAssertEqual(engine.classify(transcript: "can you read it again").intent, .repeatRequest)
        XCTAssertEqual(engine.classify(transcript: "say it again please").intent, .repeatRequest)
    }

    func testNextPageRequest() {
        XCTAssertEqual(engine.classify(transcript: "turn the page").intent, .nextPageRequest)
        XCTAssertEqual(engine.classify(transcript: "next").intent, .nextPageRequest)
    }

    func testEmotionalReaction() {
        XCTAssertEqual(engine.classify(transcript: "I am scared").intent, .emotionalReaction)
        XCTAssertEqual(engine.classify(transcript: "that made me upset").intent, .emotionalReaction)
    }

    func testQuestionIntent() {
        XCTAssertEqual(engine.classify(transcript: "why did they fight").intent, .askQuestion)
        XCTAssertEqual(engine.classify(transcript: "who is Oinky").intent, .askQuestion)
    }

    func testCorrectAnswer() {
        let answerContext = AnswerContext(expectedAnswer: "loud", answerAliases: ["noisy"], choices: ["quiet", "loud"])
        let result = engine.classify(transcript: "they were loud", answerContext: answerContext)
        XCTAssertEqual(result.intent, .answerQuestion)
        XCTAssertEqual(result.confidence, .c3Strong)
    }

    func testIncorrectAnswerFirstAttempt() {
        let answerContext = AnswerContext(expectedAnswer: "carrots", choices: ["carrots", "flowers"], attemptCount: 0)
        let result = engine.classify(transcript: "flowers", answerContext: answerContext)
        XCTAssertEqual(result.intent, .answerQuestion)
        XCTAssertEqual(result.confidence, .c2Adequate)
    }

    func testIncorrectAnswerExhaustedAttempts() {
        let answerContext = AnswerContext(expectedAnswer: "carrots", choices: ["carrots", "flowers"], attemptCount: 1)
        let result = engine.classify(transcript: "flowers", answerContext: answerContext)
        XCTAssertEqual(result.intent, .answerQuestion)
        XCTAssertEqual(result.confidence, .c1Weak)
    }

    func testCommentWithTopic() {
        let result = engine.classify(transcript: "I saw a bunny")
        XCTAssertEqual(result.intent, .comment)
        XCTAssertEqual(result.topicHint, .bunny)
        XCTAssertEqual(result.confidence, .c2Adequate)
    }

    func testCommentWithoutTopic() {
        let result = engine.classify(transcript: "blah blah zzz")
        XCTAssertEqual(result.intent, .comment)
        XCTAssertNil(result.topicHint)
        XCTAssertEqual(result.confidence, .c1Weak)
    }

    func testUnclearOnEmptyInput() {
        let result = engine.classify(transcript: "   ")
        XCTAssertEqual(result.intent, .unclear)
        XCTAssertEqual(result.confidence, .c0Unclear)
    }
}
