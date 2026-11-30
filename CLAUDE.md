# CLAUDE.md — Inkydu

Inkydu is an AI storytime companion for ages 3–5 (Head Start classrooms). A baby
penguin mascot plus a calm teacher voice read a fixed illustrated story aloud and
interact with the child by voice, like a preschool teacher doing one-on-one dialogic
reading. **It is not a chatbot.** The interaction is voice-first: the child speaks to
Inkydu and Inkydu speaks back, not a tap-through app. The narrow exception, per explicit
product-owner decision (see invariant 4's "one labeled control" note), is a single
visible, labeled "Ask Inkydu" button and a compact read-along caption — not a green
light for UI generally; every other screen element stays icon-only or narration-only.

The product embodies a pending provisional patent (`docs/Provisional_Patent.md`). Every
rule below exists to keep the shipped product matching that patent's safety architecture
and to keep the app COPPA/FERPA-compliant for classroom use. Read `docs/GAP_ANALYSIS.md`
before touching any file listed there — it enumerates every place the current code
violates a rule in this file.

## Non-negotiable invariants

These are hard rules for every future change. If a change would violate one, stop and
raise it instead of shipping it.

1. **No freeform generated language ever reaches the child.**
   Every child-facing line must be *selected* from an approved template library (see
   `docs/ARCHITECTURE.md` § Output Verifier). An output verifier gates delivery and
   rejects any string that did not originate from that library — by identity/ID, not by
   string comparison. Why: this is the patent's core safety claim, and the only realistic
   guarantee against an AI saying something unsafe or off-brand to a preschooler.
   Naturalness comes from *variant breadth*, not from loosening this rule: the template
   library should hold many phrasing variants per `(TeacherMoveID, scene, beat)`, selected
   at random at delivery time, so repeated playthroughs don't sound canned. (Decision,
   `docs/DECISIONS.md` #1 — the provisional patent's constrained-*generation* claim is
   being reconciled with this template-only architecture separately, by counsel;
   engineering does not implement generation and does not wait on that reconciliation.)
2. **The AI's only job is classification.** Child speech maps to a finite intent label,
   plus a confidence level (**C0–C3**) and a safety state (**S0–S2**), evaluated
   *independently* — confidence is never used as a proxy for safety and vice versa. S2
   bypasses the normal flow entirely into a predefined safe-response protocol. Why: this
   is the patent's stated novelty (classification, not generation) and the load-bearing
   mechanism behind invariant 1.
3. **No child data is ever persisted, under any consent flow.** No audio, no transcripts,
   no voiceprints, no names on disk — not by default, not with parent permission, not
   ever. STT text lives in memory only long enough for classification, then is discarded.
   Why: COPPA/FERPA — this product runs in classrooms with minors, and any on-disk trace
   of a child's speech or identity is a compliance failure, not just a privacy nicety.
   There is no consent-gated storage exception; if one is ever wanted (e.g. a future
   parent-facing progress report), it needs its own design and its own explicit sign-off,
   not a quiet carve-out. (Decision, `docs/DECISIONS.md` #3.)
4. **The interface must disappear.** Full-bleed illustration; mascot fixed in the
   **bottom-trailing corner** at thumb size, never repositioned — this resolves
   `docs/Inkydu_Overview.md`'s own top-vs-bottom contradiction (Gap #16); bottom-trailing
   is the one true answer, not a placeholder pending further discussion. No text labels,
   no progress bars, no transcript of the child's speech on screen, ever. Only three
   animations are allowed: a subtle idle pulse, a soft tappable pulse, and a gentle
   illustration highlight (the last of these highlights the story illustration itself, not
   the mascot — it is the Oinky Hunt hint highlight driven by `SceneFSM`'s hint ladder,
   `docs/ROADMAP.md` P2, and under Reduce Motion it appears without a fade). Why: the target user can't read, and any visible chrome breaks
   the "teacher, not app" illusion that is the whole product thesis. An invisible long-press
   on a fixed screen corner also returns to the library — no visible affordance, icon, or
   label; a child cannot discover or trigger it by exploring the screen. This is the
   teacher's session-exit and the developer's test path, and it coexists with (does not
   replace) the icon-only navigation controls described below.

   **Corrected reading: icon-only, non-text, story-world fallback controls ARE
   sanctioned — "no next/home buttons" was the wrong resolution of a real contradiction,
   and over-correcting it broke the app.** `docs/Inkydu_Overview.md`'s "Visual Fallback
   Controls" and "UI Design Principle (MVP)" sections explicitly call for an arrow icon to
   move forward, and a subtle bottom microphone listening indicator — these were deleted
   entirely in an earlier pass that read invariant 4 too literally, and before P2's FSM
   was built to advance the story on its own, that left no way to progress when
   speech recognition didn't fire. The corrected rule: forward/back arrows and a home/
   library icon are **always visible** (not "only appears when needed" as one doc phrased
   it — with recognition reliability still uneven, a control that only appears when the
   system correctly detects "the child is stuck" is not a real fallback), rendered
   icon-only with no text, soft/low-contrast/storybook-styled rather than the sharper
   outline style used for the playback row, and finger-sized (≥44pt) on both iPhone and
   iPad. The bottom mic indicator (idle/listening/thinking, icon/shape only) is the same
   kind of sanctioned exception. None of this reopens the door to text labels, progress
   bars, or a transcript — those remain forbidden. "Tap the mascot to continue" and the
   magnifying-glass hint icon are also named in `docs/Inkydu_Overview.md` but are not
   implemented yet; the hint icon in particular is Oinky Hunt/P2 scope.

   **"Full-bleed" means the illustration dominates the screen with zero competing
   chrome — not literal edge-to-edge cropping.** This is a deliberate deviation from the
   literal wording above, recorded here rather than silently reinterpreted: story
   illustrations are ~2.5:1 landscape spreads, and cropping them to fill a frame (rather
   than showing the whole spread) cuts away a large fraction of each spread's width. The
   Oinky Hunt hint mechanic (`docs/ROADMAP.md` P2) hides its subject anywhere in a
   spread, including near either edge — cropped-to-fill would put it off-screen entirely on
   some devices. The illustration must therefore render aspect-fit (whole spread visible),
   not cropped. Any remaining letterbox space is filled edge to edge by a static, blurred,
   slightly dimmed copy of the same illustration (ZIP feature adopted November 30, 2026),
   so the screen reads as full-screen with no plain bars; a soft storybook-toned color is
   only the fallback for a page with no art. The story screen also runs in landscape (not portrait) so
   the aspect-fit spread is as large as possible. This reading applies uniformly across
   phone and tablet — per `docs/Inkydu_Overview.md`, the layout must be identical on both,
   scaling proportionally, never redesigned per device class.

   **One labeled control, and visible read-along text, are sanctioned on the story
   screen — explicit product-owner decision, not a stale-doc conflict to "fix" by
   re-hiding them.** Two real, physically-tested problems drove this: (1) an icon-only
   conversational entry point was not discoverable — testing showed a child/teacher
   genuinely could not tell what an unlabeled mic-shaped icon among several other icons
   did, or that it was the way to talk to Inkydu at all; (2) Goldilocks' illustrations
   have no printed narration text, so read-along (word-by-word highlighting synced to
   Sarah's voice) has nothing to render against without an app-drawn caption. The
   resolution: exactly **one** child-facing conversational control, a large rounded
   button reading **"Ask Inkydu"** (real text, not an icon standing in for a word),
   positioned near the mascot — and a compact, lower-third read-along caption (current
   sentence/short chunk, ~20–25% of screen height, current word warm red + bold +
   ~1.1x, everything else dark ink) for all three stories. This does not reopen the
   door to UI generally: no score, no settings screen, no transcript of the child's own
   speech, no second control competing with Ask Inkydu (a bare `MicStatusButton`-style
   icon is exactly what this decision replaces, not something that coexists with it),
   and forward/back/home stay icon-only as before. If a future session is tempted to
   strip the "Ask Inkydu" label back to an icon in the name of restoring the letter of
   "no text" — don't; re-read this paragraph first.

   **Invariant 4's no-text rule (beyond the one exception above) applies to the story
   screen specifically, where the child is in control.** The launch and library screens
   are adult-facing — a parent or teacher picks the story and hands the device to the
   child *after* that point — so text labels ("My Library", book titles, etc.) are
   permitted there. This isn't a new carve-out; it's naming what the app has always done,
   so a future session doesn't "fix" those screens by
   mistake.
5. **The story never stalls.** Silence or failure → one illustration-based hint → visual
   fallback (tap the penguin) → smoothly resume reading. Never show an error to a child.
   Why: a 3–5 year old has no model for "the app is broken" — every failure must resolve
   inside the fiction of the story.
6. **Runs on the Head Start baseline hardware: iPhone 11 / iPad 7th gen class devices,
   offline-tolerant.** Why: this is deployed into classrooms with whatever hardware the
   program has, not the developer's own device tier, and Head Start sites cannot be
   assumed to have reliable connectivity.

## Target architecture

```
Mic → STT → intent classifier → confidence (C0–C3) + safety (S0–S2) evaluation, independent
    → safety gate (S2 → safe protocol, bypasses everything below)
    → FSM (scene + interaction-beat state) + teacher-move selection
    → approved template library
    → output verifier (only lets through strings that are library members)
    → TTS
```

Full type-level design, per-file migration verdicts, and the public API boundary are in
`docs/ARCHITECTURE.md`. In one paragraph: the codebase splits into `InkyduEngine` — a pure
Swift package with **zero Apple-framework imports** (compiles and unit-tests via
`swift test` with no Xcode/simulator), holding the classifier, confidence/safety
evaluation, FSM, teacher-move selection, template library, and output verifier — and a
thin `Inkydu` iOS app target holding only SwiftUI views, the microphone/STT pipeline, and
TTS. The app target should never construct a child-facing string itself; it only renders/
speaks whatever opaque, already-verified value `InkyduEngine` returns.

**Teacher-move taxonomy is canonical:** the 9-ID set — `RM, CM, VM, PM, AF, CL, RD, SB,
SE` (`docs/Safety-Processing-Teacher_Moves.md`) — is the one true set of `TeacherMoveID`
values. The 22-item move list in `docs/Inkydu_Safety_Reference_for_head_Start.md` maps
onto these 9 IDs as *content* (phrasing variants within a move), not as additional IDs.
(Decision, `docs/DECISIONS.md` #2.)

Owner scope clarification — November 14, 2026: the existing blue penguin IS Inkydu,
the selected mascot and helper/guide throughout the app. Retain the existing mascot,
mouth frames, launch art, and icon; do not generate replacements. Four unfinished
stories remain hidden and new storyboards are deferred. Oinky is a separate pig in
Bunnyfield, not the app guide; do not add him to unrelated pages or books. Existing
verified hunts remain available. Historical
artwork requests in the roadmap are superseded by this owner decision.

Owner sharing update — November 18, 2026: publish the completed work on a feature
branch for team review. This supersedes the earlier local-only preference. Keep
`main` unchanged; use a draft PR and do not merge without a separate request.

## Linux development workflow

- Primary development happens on Linux in VS Code. There is no local Xcode.
- `InkyduEngine` (once extracted per `docs/ARCHITECTURE.md`) is the only part of this repo
  that can be built and tested locally: `swift build` / `swift test`, no simulator needed.
  Prefer putting new logic there over the iOS app target whenever it doesn't strictly
  require SwiftUI, the mic, or TTS.
- The `Inkydu` iOS app target cannot be built or run locally. Device builds go through a
  **GitHub Actions macOS runner → TestFlight → the developer's iPhone**.
- The test device is an **iPhone 12 or 13**. It cannot run Apple Intelligence — do not add
  any runtime dependency on `FoundationModels` or iOS 26-only on-device model APIs; they
  are unusable on the actual test device and incompatible with the stated iPhone 11 /
  iPad 7th gen baseline besides.
- Occasional Mac access exists but should be used minimally — prefer changes that can be
  fully validated via `swift test` on Linux plus CI, reserving Mac time for things that
  truly require it (e.g. Xcode project file surgery).

## Git workflow

- One branch per roadmap phase (see `docs/ROADMAP.md`, phases P0–P5).
- One PR per phase. Each PR must leave the app buildable and demo-able.
- **Never commit directly to `main`.** All changes land via PR review, even for a
  solo-maintained repo — this is the safety net for a codebase implementing a patent
  claim, where an unreviewed regression could reintroduce a safety-invariant violation.

## Ownership

Solo-developer-owned code, IP, and a pending provisional patent. As of P0a,
`PRODUCT_BUNDLE_IDENTIFIER` (`com.inkydu.app`) and `LICENSE` (proprietary,
all-rights-reserved) are the owner's own. `DEVELOPMENT_TEAM` is an intentional literal
placeholder (`TEAMID_TBD`) in both build configs, pending an Apple Developer Program
account. **P0b (GitHub Actions macOS CI + TestFlight) is blocked on that account plus an
App Store Connect API key and must not be started until they exist** — see
`docs/ROADMAP.md`.
