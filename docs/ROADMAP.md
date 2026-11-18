> Historical design/snapshot: see [current release readiness](RELEASE_READINESS.md) and
> [story-pack format](STORY_PACK_FORMAT.md). Live agent answers described below have
> been replaced by locally selected approved templates; remote audio output is disabled.

# Roadmap

Seven phases, P0a → P0b → P1 → P3 → P2 → P4 → P5. Each phase is exactly one reviewable
PR (see `CLAUDE.md` git rule: one branch per phase, PR, never commit to `main`). The app
must remain buildable and demo-able at the end of every phase — no phase should leave the
tree in a broken state waiting on a later phase to fix it.

This order reflects `docs/DECISIONS.md`: `P0` is split into `P0a`/`P0b`, and `P3` (UI
strip) now runs before `P2` (FSM rebuild) — see each section below for why.

## P0a — Ownership + build settings (Linux-doable now)

- `PRODUCT_BUNDLE_IDENTIFIER` off `edu.former-intern.Inkydu` (`project.pbxproj:317,353`) to
  `com.inkydu.app`.
- `DEVELOPMENT_TEAM` off the departed intern's `TEAMID_REDACTED` (`project.pbxproj:301`) to the
  literal placeholder `TEAMID_TBD`, in **both** the Debug and Release configs — the
  Release config was previously missing the key entirely
  (`project.pbxproj:330-364` had no `DEVELOPMENT_TEAM` line), which would have broken
  Release/TestFlight archiving even after the Debug value was fixed. The real team ID gets
  filled in once an Apple Developer Program account exists (see P0b).
- Replace root `LICENSE` (was MIT, `Copyright (c) 2026 Inkydu-Capstone`) with a short
  proprietary/all-rights-reserved license, copyright "[Project Owner]", 2026 — exact terms
  to be reviewed by counsel later given the pending patent.
- `IPHONEOS_DEPLOYMENT_TARGET` 26.2 → 17.0 (`project.pbxproj:226,283`), and remove the
  `FoundationModels` import/usage (`AITeacherService.swift:3-4`) and its `@available(iOS
  26.0, *)` gate (`AITeacherService.swift:29-30,57-58`) — both incompatible with the
  stated hardware baseline and the owner's own test device (Gap #5). The deterministic
  fallback logic (intent heuristics, name extraction, answer matching) is untouched here —
  that's P1 scope.
- Add a shared Xcode scheme at `Inkydu.xcodeproj/xcshareddata/xcschemes/` — none exists
  today (only a user-specific scheme-management plist under the departed intern's
  gitignored `xcuserdata/`). A fresh CI checkout needs a named, shared scheme to build
  against; this is prep for P0b, done now since it's just a project file, not CI itself.

## P0b — GitHub Actions macOS CI + TestFlight (blocked)

- Add the CI/TestFlight workflow under `.github/workflows/` — none exists today
  (confirmed: no `.github` path anywhere in the repo).
- **Blocked** on the owner obtaining an Apple Developer Program account and an App Store
  Connect API key. Do not start this phase until both exist; do not let it block P1.

## P1 — Extract `InkyduEngine`; safety architecture + output verifier + template library

- Create `Package.swift` (net-new — none exists) for `InkyduEngine`, per
  `docs/ARCHITECTURE.md`'s per-file verdict table.
- Build `ConfidenceEvaluator` (C0–C3), `SafetyEvaluator` (S0–S2, independent scale, S2
  bypass), `OutputVerifier`, and `TemplateLibrary` (restructured from
  `TeacherResponses.swift`, keyed by the canonical 9-value `TeacherMoveID` — see
  `CLAUDE.md` § Target architecture and `docs/DECISIONS.md` #2). Populate the library with
  multiple phrasing variants per `(TeacherMoveID, scene, beat)` and randomize selection at
  delivery time (`docs/DECISIONS.md` #1) — this is where naturalness comes from, not from
  any form of generation.
  Deterministic fallback classification logic moves from `AITeacherService.swift` into the
  engine's classifier; the `LanguageModelSession`/freeform-generation path (already removed
  in P0a) and both name-extraction code paths are deleted, not moved (Gaps #1, #2, #7).
- Unit tests proving invariant 1: the exhaustive `(Intent, Confidence, Safety, FSMState)`
  sweep and the `ApprovedLine` construction lockdown described in
  `docs/ARCHITECTURE.md` § Test strategy. This is the first test coverage the repo has had
  at all (Gap #11).

**Why third:** this is the load-bearing safety work and the core of the patent (Gap #2);
everything downstream (UI strip, FSM, story-pack) depends on the engine boundary existing
first so later phases have something concrete to call into rather than reaching back into
`StoryExperienceViewModel`'s current ad hoc logic.

## P3 — Strip child UI to invariant 4

- Remove `TranscriptBadge` (`ContentView.swift:537-589`) and `StoryStatusBadge`
  (`ContentView.swift:478-535`) entirely — no text or status chrome shown to the child
  (Gap #6).
- Remove `ArrowButton` (`ContentView.swift:591-608`) and `HomeButton`
  (`ContentView.swift:610-622`) entirely. Replace all visible navigation with the one
  decided exception (`docs/DECISIONS.md` #6, `CLAUDE.md` invariant 4): an **invisible
  long-press on a fixed screen corner** returns to the library — no visible affordance,
  icon, or label. This is the teacher's session-exit and the developer's test path, and it
  is the only sanctioned navigation control.
- Replace whatever chrome is removed with the three invariant-4-allowed animations only
  (idle pulse, tappable pulse, illustration highlight).

**Why before P2 (moved up from originally after P2):** P2 and P3 both touch
`StoryExperienceViewModel.swift` and `ContentView.swift` heavily. Stripping the UI first,
while the current ad hoc flow still works underneath it, means the FSM in P2 gets built
directly against the already-simplified UI — rather than building the new FSM against a
UI that's about to be gutted anyway. (`docs/DECISIONS.md` #5.)

## P2 — Scene/interaction-beat FSM + Oinky Hunt + hint ladder

- Build `SceneFSM` and `OinkyHuntBeat` per `docs/ARCHITECTURE.md`.
- Restructure `story.json` from its current flat 12-page/5-interaction shape into 12
  scenes × 2 interaction beats each (comment beat, then Oinky Hunt beat), matching the FSM
  schema in `docs/Inkydu_Overview.md`. Delete `StoryModels.swift`'s hardcoded interaction
  duplicate (`StoryModels.swift:69-127`) — content lives only in story data from here on
  (Gap #8).
- Replace the ad hoc callback chain and boolean/`Task` soup in
  `StoryExperienceViewModel.swift` (`playCurrentPageFromStart` → `afterNarrationFinished` →
  `beginListening` → `handleTranscript` → `deliverTurnPlan` → `afterTurnPlan`) with calls
  into the new FSM, against the UI already simplified in P3.

## P4 — Story-pack architecture

- Manifest JSON + assets + FSM per story, replacing `StoryController`'s current
  single-hardcoded-filename assumption
  (`StoryController.swift:18-19,25-27`, called from `StoryExperienceViewModel.swift:77-79`
  with the literal `"story"` from `ContentView.swift:22`) (Gap #8 root cause).
  Move `NarrationManager`'s per-story `speechOptimizedText` substitutions
  (currently hardcoded for this one story's exact wording) into story-content data.
- Migrate "The Bunnyfield and McFluff Feud" (`docs/BunnyfieldandMcFluff.pdf`, 12 pages,
  matching the BF01–BF12 scene schema in `docs/Inkydu_Overview.md`) as story-pack #1 under
  the new architecture.
- Swap in official mascot/UI art per `docs/ASSET_REQUIREMENTS.md` if it has arrived by
  this point — the `.imageset` structure is designed so this is a drop-in file swap, not a
  code change.
- Make new stories drop-in content (manifest + assets + FSM data), not new Swift code —
  this is what lets the `LibraryShelf`'s four currently-placeholder slots
  (`ContentView.swift:158-231`) become real.

## P5 — Asset compression, test coverage, TestFlight pilot

- Compress the 12 page PNGs (currently ~1.37–1.93 MB each, ~20 MB total for one story,
  Gap #15) — target size TBD, but needs to scale to 5 stories without ~100 MB of bundled
  images.
- Expand test coverage beyond P1's invariant-1 proof to cover the FSM (P2) and story-pack
  loading (P4).
- First TestFlight pilot build via the P0b CI pipeline, to the owner's iPhone 12/13.

## Summary table

| Phase | Scope | Depends on |
|---|---|---|
| P0a | Ownership, build settings, shared scheme | — |
| P0b | CI/TestFlight (blocked on Apple Developer account + API key) | P0a |
| P1 | `InkyduEngine`, safety architecture, output verifier, first tests | P0a |
| P3 | Strip child UI to invariant 4, named nav exception | P1 |
| P2 | Scene/interaction-beat FSM, Oinky Hunt | P1, P3 |
| P4 | Story-pack architecture, migrate Bunnyfield, drop-in stories | P2, P3 |
| P5 | Asset compression, test coverage, TestFlight pilot | P4, P0b |
