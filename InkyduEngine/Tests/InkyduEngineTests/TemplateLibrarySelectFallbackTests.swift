import XCTest
@testable import InkyduEngine

/// `TemplateLibrary.select(for:rng:)` used to `precondition()`-crash on any key with no
/// content — a missing/mismatched `(move, context)` pair (e.g. a future `MoveSelector` bug)
/// would take the whole app down mid-story, directly violating invariant 5 (the story
/// never stalls, never shows an error to the child). This needs `@testable` since
/// `select`/`fallbackKey` are module-internal by design (see `TemplateLibrary`'s doc
/// comments) — that's fine, this test is exercising the safety net itself, not the public
/// API surface (`PublicAPIOnlyUsageTests` already covers that separately).
final class TemplateLibrarySelectFallbackTests: XCTestCase {
    func testSelectFallsBackInsteadOfCrashingOnAMismatchedKey() {
        // VM only ever has .slot(.vocabularyGeneric) content -- .topic(.bunny) under VM
        // is a combination MoveSelector never produces and TemplateLibrary+*Content.swift
        // never populates.
        let mismatchedKey = TemplateKey(move: .vocabularyMove, context: .topic(.bunny))
        XCTAssertFalse(TemplateLibrary.standard.hasContent(for: mismatchedKey), "sanity check: this key must genuinely have no content")

        var rng = SeededGenerator(seed: 21)
        let line = TemplateLibrary.standard.select(for: mismatchedKey, rng: &rng)

        let fallbackIDs = Set(TemplateLibrary.standard.variants(for: TemplateLibrary.fallbackKey).map(\.id))
        XCTAssertTrue(fallbackIDs.contains(line.id), "select(for:) on a missing key must return a line from the fallback key, not crash")
    }

    func testFallbackKeyItselfIsAlwaysPopulated() {
        XCTAssertTrue(TemplateLibrary.standard.hasContent(for: TemplateLibrary.fallbackKey))
    }

    func testSelectStillReturnsExactContentForAPopulatedKey() {
        // The fallback path must not shadow normal, populated lookups.
        let populatedKey = TemplateKey(move: .sessionEnd, context: .slot(.storyFinished))
        var rng = SeededGenerator(seed: 8)
        let line = TemplateLibrary.standard.select(for: populatedKey, rng: &rng)

        XCTAssertEqual(line.id.key, populatedKey)
    }
}
