> Historical design/snapshot: see [current release readiness](RELEASE_READINESS.md) and
> [story-pack format](STORY_PACK_FORMAT.md). Live agent answers described below have
> been replaced by locally selected approved templates; remote audio output is disabled.

# Architecture — `InkyduEngine` / `Inkydu` Split

## Why split at all

Today everything lives in one Xcode app target (11 Swift files, 3,675 lines, under
`Inkydu/`), with no test target, no `Package.swift`, and no way to run any of the logic
outside a simulator/device. The safety architecture this product is built around (see
`CLAUDE.md`) — classification → confidence/safety evaluation → FSM → template selection →
output verification — is pure logic with no dependency on SwiftUI, the microphone, or
speech synthesis. It should be developable and testable on Linux without Xcode, and its
correctness (specifically: "no unapproved string can reach the child") should be provable
by an exhaustive test suite, not by manual QA on a device.

The split: **`InkyduEngine`** — a new Swift package, zero Apple-framework imports,
builds and tests via `swift build` / `swift test` on Linux — holds the classifier,
confidence evaluator, safety evaluator, FSM, teacher-move selection, template library, and
output verifier. The existing **`Inkydu`** app target shrinks to SwiftUI views, mic/STT,
and TTS only, and calls into `InkyduEngine` for every decision about *what* to say or *what
state the story is in*.

## Per-file verdict

| File | Verdict | Why |
|---|---|---|
| `InkyduApp.swift` | **Stays in app** | UIKit/SwiftUI entry point only. |
| `ContentView.swift` | **Stays in app**, but `TranscriptBadge` is deleted | Pure SwiftUI; `TranscriptBadge` (`ContentView.swift:537-589`) violates invariant 4 outright and has no engine-side equivalent to move to — it's just removed (`docs/ROADMAP.md` P3). |
| `InkyduCharacterView.swift` | **Stays in app** | SwiftUI mascot rendering. `PenguinAnimationMode` (`InkyduCharacterView.swift:3-9`) is replaced by consuming a new engine-owned `AnimationCue` (idle / tappable-pulse / illustration-highlight — exactly the three invariant-4 allows) instead of the current five-value app-local enum. |
| `StoryController.swift` | **Move, with rewrite** | The `Foundation`-only JSON decode (`StoryController.swift:18-33`) is portable, but `Bundle.main` resource lookup is app-specific, not engine logic. Split: `InkyduEngine` takes injected `Data`/`[Scene]` and owns page/scene navigation as FSM transitions; a thin app-side loader reads `story.json` (or, post-P4, a story-pack manifest) from the bundle and hands bytes to the engine. |
| `StoryModels.swift` | **Move, with rewrite** | `StoryDocument`/`StoryPage` (`StoryModels.swift:1-68`) become the seed for the new `Scene`/`InteractionBeat` model. `StoryInteractionFactory`'s hardcoded switch-case duplicate of interaction content (`StoryModels.swift:69-127`) is **deleted**, not moved — content must live only in story data once the engine exists, per Gap #8. |
| `StoryExperienceViewModel.swift` | **Split** | This is the biggest change. Its pure turn-planning logic (deciding *what* the next teacher move/response is, hint-ladder counting) moves into the engine as the new FSM + turn-planner. Everything that owns `MicManager`/`NarrationManager` instances, the four `Task` handles (`autoAdvanceTask`, `retryListeningTask`, `characterResetTask`, `speechMonitorArmTask`, declared `StoryExperienceViewModel.swift:39-42`), and the ~15 `@Published` UI-state booleans stays in the app as a thin `StoryOrchestrator` that calls the engine and drives the two Apple-only managers. |
| `AITeacherService.swift` | **Split** | The deterministic fallback logic (keyword-heuristic intent classification, token-overlap answer matching) is portable and moves into the engine's classifier, rewritten to emit `(Intent, Confidence, Safety)` instead of a bare `Bool`. The `FoundationModels`/`LanguageModelSession` path (`AITeacherService.swift:57-147`) and both name-extraction code paths (`AITeacherService.swift:139,466-490`) are **deleted, not moved** — they're the invariant-1/Gap-#1 and Gap-#7 violations themselves. If an on-device LLM is kept at all going forward, its only legal output is a classification signal for the engine to consume — never a spoken string — and that call site stays app-side (`FoundationModels` is Apple-only regardless). |
| `InkyduAIModels.swift` | **Move, with rewrite** | `ChildIntent`, `teachingMove`, `InkyduTurnPlan` (`InkyduAIModels.swift:3-34`) seed the engine's `Intent`, `TeacherMoveID`, `TurnContext` types. `StorySessionProfile`'s in-memory name/attempt tracking (`InkyduAIModels.swift:71-105`) is re-scoped to attempt-count only — the `childName` field is dropped entirely (Gap #7). |
| `TeacherResponses.swift` | **Move, with rewrite** | This is the closest thing today to a template library (static string-literal banks, `TeacherResponses.swift`). It moves into the engine and is restructured from ad hoc arrays into a `TemplateLibrary` keyed by the canonical `TeacherMoveID` (below), so the output verifier can check membership. |
| `MicManager.swift` | **Stays in app** | `AVFoundation`/`Speech`-only; not portable to Linux by definition. |
| `NarrationManager.swift` | **Stays in app**, de-hardcode story-specific text | `AVFoundation`-only. `speechOptimizedText`'s per-story substitutions (`NarrationManager.swift`, e.g. `"McFluff's"` → `"McFluffs"`) should move into story content data or the template library, not live as a hardcoded string replacement in the generic TTS wrapper — otherwise every new story needs a code change here. |
| `story.json` | **Move, with rewrite (content)** | Restructured from the current flat 12-page/5-interaction array into 12 scenes × 2 interaction beats each (comment beat + Oinky Hunt beat with hint ladder), consumed by the new FSM. See `docs/ROADMAP.md` P2. |

## New types (none of these exist today)

- **`SceneFSM`** — states `sceneEntry → commentBeat → oinkyHuntBeat(hintLevel: 0...N) →
  autoContinue → nextScene`. Transitions are driven by classified intent + confidence,
  replacing the current implicit state spread across `StoryExperienceViewModel`'s boolean
  flags and cancellable tasks.
- **`ConfidenceEvaluator`** — maps raw classifier signal to `Confidence { c0Unclear,
  c1Weak, c2Adequate, c3Strong }`.
- **`SafetyEvaluator`** — independent scale `Safety { s0Normal, s1Caution, s2Escalate }`.
  S2 short-circuits the FSM into a fixed `SafeProtocol` state, bypassing normal move
  selection entirely, regardless of confidence (Gap #4 — these two scales must never be
  merged).
- **`OutputVerifier`** — `verify(candidate: ApprovedLine, library: TemplateLibrary) ->
  ApprovedLine?`. A pure function that only returns a value if the candidate's *identity*
  (an ID, not a string comparison) is a member of the library. This is the actual
  enforcement point for invariant 1 — every other component earlier in the pipeline exists
  to feed this gate, not to replace it.
- **`TeacherMoveID`** — canonical 9-value enum: `RM, CM, VM, PM, AF, CL, RD, SB, SE`,
  adopted from `docs/Safety-Processing-Teacher_Moves.md` as the engineering base (Gap #14
  — reconciling the 22-item content list and the patent's differing definitions against
  this set is a content decision, tracked in `docs/GAP_ANALYSIS.md`, not blocking this
  architecture).
- **`OinkyHuntBeat`** — hint-ladder struct (attempt count → hint index → auto-reveal and
  continue), replacing the current ad hoc `autoAdvanceTask`/`retryListeningTask` timer
  logic.

## Public API surface (`Inkydu` app → `InkyduEngine`)

```swift
engine.classify(transcript: String, context: TurnContext) -> ClassificationResult // {intent, confidence, safety}
engine.advance(_ event: FSMEvent) -> FSMState
engine.selectResponse(for: TurnContext) -> ApprovedLine   // move-selection -> template pick -> OutputVerifier.verify, internally
engine.currentAnimationCue() -> AnimationCue              // idle / tappable-pulse / illustration-highlight only
```

The app never sees raw classifier internals, template string arrays, or FSM internals —
only opaque `ApprovedLine` (an ID plus its resolved display string), `FSMState`, and
`AnimationCue` values that it renders or speaks verbatim. This boundary is what makes
invariant 1 enforceable by construction: the app has no code path that can construct a
child-facing string itself.

## Test strategy — proving invariant 1 on Linux, no simulator

- **Exhaustive domain sweep.** `Intent`, `Confidence`, `Safety`, and `FSMState` are all
  small, closed enums — enumerate every `(Intent, Confidence, Safety, FSMState)` tuple and
  assert `selectResponse` returns a member of `TemplateLibrary.allLines` for every single
  combination. This is a full sweep, not sampling — the whole point is that "no unapproved
  string can reach the child" is provable, not merely likely.
- **Construction lockdown.** `ApprovedLine` gets no public initializer outside the
  `InkyduEngine` module, so no code path anywhere (including future app-side code) can
  synthesize a novel string and pass it to `OutputVerifier` as if it were library-sourced.
- **Fuzz the classifier.** Property-based tests feed `classify` random/garbage
  transcripts and assert it never throws and always returns a valid `(Intent, Confidence,
  Safety)` triple — never `nil`, never free text.
- **S2 always wins.** Combinatorial sweep asserting any input tagged `S2` routes to
  `SafeProtocol` regardless of intent or confidence, independent of the confidence-scale
  tests above (Gap #4).

## Combine

`Combine` is Apple-only and unavailable on Linux. `StoryController.swift` and
`StoryExperienceViewModel.swift` both currently use `@Published`/`ObservableObject`
(`import Combine`) — none of that moves into `InkyduEngine`. Engine APIs are plain
synchronous functions returning structs/enums, or native Swift `async/await` where genuine
asynchrony is needed (never `Combine` publishers). The app wraps engine output in a new
thin `StoryOrchestrator: ObservableObject` at the boundary, re-publishing engine state
changes as `@Published` properties for SwiftUI to observe — `Combine` lives only in the
app target, never in the engine. `StoryModels.swift` and `InkyduAIModels.swift` already
import only `Foundation`, so they don't have this problem.

## Track 1 implementation update — November 18, 2026

`SceneFSM` is now an event/effect reducer for the full scheduled scene flow, not just
a hunt beat indicator. Prompt completion, answer classification results, silence,
transport failure, timer expiry, and taps enter the reducer. It owns bounded answer
and clarification counts, retry/reveal/choice policy, the hunt hint ladder, safe
protocol continuation, replay, and page advancement. The app performs effects and
reports completion using a scene/revision token; it never stores child speech in the
scene. The old `afterTurnPlan` decision chain and separate advancement/retry/hunt
timers have been removed. See [Track 1 completion](TRACK1_COMPLETION.md) for the
numbered requirements and verification boundaries.
