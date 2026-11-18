import XCTest
@testable import InkyduEngine

final class SceneFSMTests: XCTestCase {
    func testHuntDoesNotMistakeCannotFindForSuccess() {
        XCTAssertEqual(OinkyHuntBeat.classify("I can't find Oinky"), .notFound)
        XCTAssertEqual(OinkyHuntBeat.classify("Where is the pig?"), .notFound)
        XCTAssertEqual(OinkyHuntBeat.classify("I found him!"), .found)
        XCTAssertEqual(OinkyHuntBeat.classify("There he is"), .found)
        XCTAssertEqual(OinkyHuntBeat.classify("I like carrots"), .unrelated)
    }
    func testAllBeatConfigurationsProgressWithoutStalling() {
        for hasComment in [false, true] {
            for hasHunt in [false, true] {
                var scene = SceneFSM(hasComment: hasComment, hasHunt: hasHunt)
                scene.advance(.narrationFinished)
                if hasComment { XCTAssertEqual(scene.state, .comment); scene.advance(.commentFinished) }
                if hasHunt {
                    XCTAssertEqual(scene.state, .hunt)
                    XCTAssertEqual(scene.advance(.unsuccessfulAttempt), .hint)
                    XCTAssertEqual(scene.advance(.unsuccessfulAttempt), .fallback)
                    scene.advance(.fallbackExpired)
                }
                XCTAssertEqual(scene.state, .continuing)
                XCTAssertEqual(scene.advance(.narrationFinished), .continuing)
            }
        }
    }

    func testFoundBeforeOrAfterHintAndFallbackContinues() {
        for attempts in 0...2 {
            var scene = SceneFSM(hasComment: false, hasHunt: true)
            scene.advance(.narrationFinished)
            for _ in 0..<attempts { scene.advance(.unsuccessfulAttempt) }
            XCTAssertEqual(scene.advance(.foundTarget), .continuing)
        }
    }

    func testSafetyInterruptsEveryReachableBeatAndCannotBeOverridden() {
        for attempts in 0...3 {
            var scene = SceneFSM(hasComment: true, hasHunt: true)
            scene.advance(.narrationFinished)
            if attempts > 0 { scene.advance(.commentFinished) }
            if attempts > 1 { scene.advance(.unsuccessfulAttempt) }
            if attempts > 2 { scene.advance(.unsuccessfulAttempt) }
            XCTAssertEqual(scene.advance(.safetyEscalated), .safeProtocol)
            for event: SceneFSM.Event in [.narrationFinished, .commentFinished, .foundTarget,
                                         .unsuccessfulAttempt, .fallbackExpired, .continueTapped] {
                XCTAssertEqual(scene.advance(event), .safeProtocol)
            }
        }
    }
}
