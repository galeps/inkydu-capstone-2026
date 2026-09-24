# Phase 0 Brief — Repo Orientation & Architecture Plan

## Who I am / constraints
- Solo developer. Four interns built the current code as a capstone; they have left.
  I own the code, the IP, and a pending provisional patent.
- I develop on **Linux** in VS Code. No local Xcode. I have occasional Mac access but
  want to use it minimally.
- Device builds go through a **GitHub Actions macOS runner** → TestFlight → my iPhone.
- Test device is an **iPhone 12 or 13**. It cannot run Apple Intelligence.

## Read first (do not skip)
Read every file in `docs/`. Convert the `.docx` files to markdown next to the originals
(`docs/*.md`) so they are greppable in future sessions. `docs/Bunnyfield*.pdf` is the
illustrated story the app narrates. `docs/inkydu_character_reference.jpg` is the mascot.
Then read the entire Swift codebase under `Inkydu/` and `Inkydu.xcodeproj/project.pbxproj`.

## The product in one paragraph
Inkydu is an AI storytime companion for ages 3–5, starting in Head Start classrooms. A
baby penguin mascot plus a calm teacher voice read a fixed illustrated story aloud and
interact with the child by voice, like an excellent preschool teacher doing one-on-one
dialogic reading. It is NOT a chatbot. The child never sees text or buttons.

## Non-negotiable invariants
1. **No freeform generated language ever reaches the child.** Every child-facing line is
   *selected* from an approved template library. An output verifier gates delivery and
   rejects any string not originating from that library.
2. The AI's only job is **classification**: map child speech to a finite intent label
   plus a confidence level (C0–C3) and a safety state (S0–S2). Confidence and safety are
   evaluated independently. S2 bypasses normal flow into a predefined safe protocol.
3. **No child data persisted.** No audio, no transcripts, no voiceprints, no names on
   disk. STT text lives in memory for classification, then is discarded. COPPA/FERPA.
4. **The interface must disappear.** Full-bleed illustration, mascot fixed in one corner
   at thumb size, never repositioned. No text labels, no next/home buttons, no progress
   bars, no transcript on screen. Only three animations allowed (subtle idle, soft
   tappable pulse, gentle illustration highlight).
5. **The story never stalls.** Silence or failure → one illustration-based hint → visual
   fallback (tap the penguin) → smoothly resume reading. Never show an error to a child.
6. Runs on the Head Start baseline: iPhone 11 / iPad 7th gen class hardware, offline-tolerant.

## Known gaps I have already identified (verify and expand, don't just echo)
- `AITeacherService.swift` prompts Apple FoundationModels to *write* `spokenReply` and
  speaks it directly to the child. This violates invariant 1 and the patent's output
  verification claim. It is the single most important thing to fix.
- No confidence (C0–C3) or safety-state (S0–S2) layer exists anywhere in the codebase.
  This is the core of the patent; the product does not currently embody its own IP.
- `story.json` is a flat 12-page list with 5 quiz-style Q&As. The spec calls for scenes
  containing *interaction beats* (comment beat, then the recurring "find Oinky the hidden
  pig" beat, then hint ladder). The recurring Oinky Hunt mechanic does not exist at all.
- `ContentView.swift` contains `TranscriptBadge` (displays the child's speech as text on
  screen), `StoryStatusBadge`, `ArrowButton`, `HomeButton` — all violate invariant 4.
- The LLM prompt instructs extraction of the child's name from speech. In-memory only
  (verified: no UserDefaults/FileManager writes) but contradicts the safety spec.
- `IPHONEOS_DEPLOYMENT_TARGET = 26.2` and FoundationModels require iPhone 15 Pro or newer.
  Incompatible with both my test device and the stated Head Start baseline.
- `PRODUCT_BUNDLE_IDENTIFIER = edu.former-intern.Inkydu` and `DEVELOPMENT_TEAM = TEAMID_REDACTED`
  belong to a departed intern. LICENSE is MIT — wrong for a patented commercial product.
- Library screen is cosmetic: five wooden shelves, one real book, placeholder rectangles.
  `StoryController` hardcodes a single `story.json`. I need 4–5 more stories.
- Twelve page PNGs at 1.4–1.9 MB each ≈ 20 MB for one story. Will not scale to five.

## Deliverables for this session — DOCUMENTS ONLY, NO SWIFT CHANGES
1. **`CLAUDE.md`** at repo root: the invariants above stated as enforceable rules; the
   target architecture (Mic → STT → intent classifier → confidence + safety evaluation →
   safety gate → FSM + teacher-move selection → approved template library → output
   verifier → TTS); the Linux workflow; and the git rule — branch per phase, PR, never
   commit directly to `main`.
2. **`docs/GAP_ANALYSIS.md`**: every contradiction between the code and `docs/`, ranked
   by severity, each with `file:line` references. Include anything I missed above.
3. **`docs/ARCHITECTURE.md`**: proposal to split the codebase into `InkyduEngine` — a pure
   Swift package with **zero Apple-framework imports**, holding the classifier, confidence
   and safety evaluation, FSM, teacher-move selection, template library, and output
   verifier, so it compiles and unit-tests on Linux via `swift test` — and a thin `Inkydu`
   iOS app target holding only SwiftUI views, mic, and TTS. List exactly which existing
   types move where, and which need rewriting because they currently mix concerns.
4. **`docs/ROADMAP.md`**: phased plan where each phase is one reviewable PR that leaves
   the app buildable and demo-able. Assume this order unless you have a concrete reason
   to change it, and say so if you do:
   - P0: ownership + build settings (bundle ID, team, license, deployment target → iOS 17,
     remove FoundationModels, add GitHub Actions macOS CI + TestFlight workflow)
   - P1: extract InkyduEngine; safety architecture + output verifier + template library,
     with unit tests proving no unapproved string can reach the child
   - P2: scene/interaction-beat FSM + the Oinky Hunt mechanic and hint ladder
   - P3: strip the child UI to invariant 4
   - P4: story-pack architecture (manifest JSON + assets + FSM), migrate Bunnyfield,
     make new stories drop-in content rather than code
   - P5: asset compression, test coverage, TestFlight pilot build

## Rules for this session
- Do not modify any `.swift` file or the Xcode project.
- Where the spec docs contradict each other or the code, surface the conflict and
  recommend a resolution — do not silently pick one.
- Be concrete. `file:line` over prose. If something is a genuine judgment call about
  product or budget rather than engineering, label it as mine to make.
- When the four documents are written, stop and summarize what needs my decision.
