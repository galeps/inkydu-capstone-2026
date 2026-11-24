import XCTest
import SwiftUI
import UIKit
@testable import Inkydu

/// Regression coverage for final-ask-inkydu-flow #2/#29: exactly one child-facing
/// conversational control, with a real text label, that can never start a second turn
/// while one is already active.
final class AskInkyduButtonPresentationTests: XCTestCase {
    @MainActor
    func testAskControlFitsCompactLandscapeAtLargestTextSize() async {
        for state: ChildFacingState in [.reading, .preparing, .listening, .thinking, .speaking] {
            let view = AskInkyduButton(childFacingState: state, askInkyduState: .idle, action: {})
                .environment(\.dynamicTypeSize, .accessibility5)
            let host = UIHostingController(rootView: view)
            let size = host.sizeThatFits(in: CGSize(width: 336, height: 1000))
            XCTAssertLessThanOrEqual(size.width, 336, "State \(state) must fit beside the caption")
            XCTAssertGreaterThanOrEqual(size.height, 44)
            XCTAssertLessThan(size.height, 260, "Control must leave room for the mascot and page navigation")
        }
    }

    // The button must contain real, readable text — not stand in for a word with an
    // icon alone (item #2: "The button must literally contain readable text: Ask
    // Inkydu"). Whether it's actually the ONLY microphone-shaped control visually is a
    // physical/visual check (docs/FINAL_DEMO_PHYSICAL_TEST.md TEST 1) — MicStatusButton
    // itself no longer exists as a type in ContentView.swift at all, which is the
    // structural side of this fix.
    func testAskInkyduHasVisibleTextLabel() {
        XCTAssertEqual(AskInkyduButtonPresentation.label(for: .reading), "Ask Inkydu")
        XCTAssertFalse(AskInkyduButtonPresentation.label(for: .reading).isEmpty)
    }

    func testLabelReflectsEachState() {
        XCTAssertEqual(AskInkyduButtonPresentation.label(for: .preparing), "Getting ready...")
        XCTAssertEqual(AskInkyduButtonPresentation.label(for: .listening), "I'm listening!")
        XCTAssertEqual(AskInkyduButtonPresentation.label(for: .thinking), "Hmm...")
        XCTAssertEqual(AskInkyduButtonPresentation.label(for: .speaking), "Ask Inkydu")
    }

    // The core "exactly one control, one owner of the mic" guarantee: a tap must never
    // start a second, competing conversation turn while the Agent is speaking, or while
    // a scheduled comprehension question already owns the microphone.
    func testExactlyOneChildFacingMicrophoneControl() {
        // Agent actively speaking — must be disabled regardless of askInkyduState.
        XCTAssertFalse(AskInkyduButtonPresentation.isInteractive(childFacingState: .speaking, askInkyduState: .agentSpeaking))

        // A scheduled comprehension question owns the mic (askInkyduState is .idle,
        // meaning Ask Inkydu itself isn't the cause of this listening/preparing/thinking
        // state) — must be disabled so a tap can't start a competing Ask Inkydu turn.
        XCTAssertFalse(AskInkyduButtonPresentation.isInteractive(childFacingState: .listening, askInkyduState: .idle))
        XCTAssertFalse(AskInkyduButtonPresentation.isInteractive(childFacingState: .preparing, askInkyduState: .idle))
        XCTAssertFalse(AskInkyduButtonPresentation.isInteractive(childFacingState: .thinking, askInkyduState: .idle))

        // Ordinary reading (narration playing or page idle) — interactive, this is the
        // primary entry point.
        XCTAssertTrue(AskInkyduButtonPresentation.isInteractive(childFacingState: .reading, askInkyduState: .idle))
        XCTAssertTrue(AskInkyduButtonPresentation.isInteractive(childFacingState: .speaking, askInkyduState: .idle))

        // Ask Inkydu's OWN listening/preparing/thinking (askInkyduState != .idle) —
        // interactive, so the child can cancel/end early.
        XCTAssertTrue(AskInkyduButtonPresentation.isInteractive(childFacingState: .listening, askInkyduState: .listening))
        XCTAssertTrue(AskInkyduButtonPresentation.isInteractive(childFacingState: .preparing, askInkyduState: .preparingConversation))
        XCTAssertTrue(AskInkyduButtonPresentation.isInteractive(childFacingState: .thinking, askInkyduState: .understanding))
    }
}
