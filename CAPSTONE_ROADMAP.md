# Current implementation status — November 30, 2026

Track 1 implementation and local verification are complete: 65 engine tests and
108 app tests passed at that checkpoint; the Track 2 update passes 111 app tests.
The numbered worksheet mapping is documented in
[Track 1 completion](docs/TRACK1_COMPLETION.md). The owner now requests sharing on
a feature branch for team review, leaving `main` unchanged. Remote CI results are
pending publication.

Track 2's local content/polish work is documented by worksheet number in
[Track 2 status](docs/TRACK2_STATUS.md). The unsigned arm64 iOS Release build,
enabled-page alignment, asset budgets, and five packaged privacy manifests pass
local checks. Physical baseline/accessibility acceptance, provider privacy evidence,
and Apple account/submission inputs remain outstanding. The owner confirmed these
inputs are not ready and requested completing everything possible locally.

The original roadmap below describes the starting snapshot. See
[release readiness](docs/RELEASE_READINESS.md) for current implemented work, test evidence,
and remaining content/account/device work. See [story-pack format](docs/STORY_PACK_FORMAT.md)
for the new content layout.

Implemented in this update: executable app-test CI with simulated narration, template-only
Ask Inkydu and question detours, safety-first turn handling, scene state and the first
verified Oinky Hunt, all seven books migrated to validated manifests, pronunciation data
moved out of Swift, image compression, accessibility improvements, backend authentication
hardening, asset-production audits, and release preparation. The follow-up adds adult device enrollment, revocable credentials,
short-lived backend sessions, rate limiting, Keychain storage, the private-agent release
path, all Bunnyfield comment beats, and seven verified hunts.

Remaining in the current scope: approved-line Sarah recordings, physical baseline-device
and accessibility acceptance, live provider privacy review, and release-account setup.
Four unfinished books, mascot replacement, and additional Oinky artwork are deferred
or removed by the owner's scope clarification below.
No credentials, review approvals, physical-device results, or store publication were
assumed or fabricated.

Shared / either-person review update — November 30, 2026: audio-session ownership
is unchanged. The coordinator's documentation points to `VERIFY_REC_AUDIO_FIX.md`
and calls for a second reviewer on handoff changes. The physical checklist names the
files that trigger a rerun. Cross-review remains required when publishing a PR that
touches `StoryExperienceViewModel.swift` or the audio coordinator.

The ZIP's blurred story backdrop has been integrated with the local Track 2 layout;
the whole spread, clear hunt footer, and accessibility fixes remain in place.

---

## Current owner scope — November 14, 2026

- Keep the existing blue penguin as Inkydu, the app-wide helper/guide. No mascot redesign.
- Use the three enabled books. Defer artwork/storyboards for the four unfinished books.
- Keep Oinky as the Bunnyfield hunt character. No new pig insertions into illustrations.
- Add local, approved spoken navigation help to the launch, library, classroom setup,
  and ending screens; retain the story-screen Ask Inkydu experience.
- November 18 update: share work on a feature branch for team review; leave `main`
  unchanged. This supersedes the earlier local-only preference.

The original requirements below remain historical context. Deferred content and artwork
are not current completion blockers. Physical-device acceptance,
provider review, and release-account setup still require their actual inputs.

---

## Original roadmap (historical snapshot)

# Capstone Roadmap

Welcome to Inkydu. This doc is your starting point: what the app already does, what's
genuinely left to make it "world class" (App-Store-ready, classroom-durable, and
pleasant to actually use), and how the work splits between the two of you.

Read `CLAUDE.md` first, in full, before touching code. It's not optional background — it
encodes hard product/safety invariants (no freeform AI text ever reaches a child, no
child audio/text is ever persisted, a fixed teacher-move template library, specific UI
rules) that every task below must respect. `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, and
`docs/GAP_ANALYSIS.md` are the next three things to read — they explain *why* the code is
shaped the way it is, including some deliberately-not-yet-fixed rough edges you'll run
into.

**Two things are missing from this copy on purpose:** the original repo's git history
(so no one's personal information ships with it), and the provisional patent application
document (a legal/IP call, not a code one — ask the project owner directly if you need
the patent details for context on any task).

## Current state (as of this snapshot)

Done: `InkyduEngine` (the safety/classification core — pure Swift, `swift test` on any
machine, no Xcode needed), the output-verifier/template-library architecture, the child
UI stripped to the invariant-4 rules, GitHub Actions CI, and a TestFlight pipeline. Seven
stories exist as flat `storyN.json` files with hardcoded interactions. A live ElevenLabs
conversational-AI integration handles both the "Ask Inkydu" button and scheduled
comprehension questions, with a local deterministic engine (never the AI) deciding
correctness/grading. Read-along word-highlighting works for stories that have alignment
data.

Not done: the scene/interaction-beat FSM and "Oinky Hunt" hint mechanic (`docs/ROADMAP.md`
P2), the story-pack architecture (P4 — right now every story is bespoke Swift/JSON, not a
drop-in content pack), real mascot art (still AI-generated placeholders, see
`docs/ASSET_REQUIREMENTS.md`), and asset/test-coverage cleanup (P5). There's also a real,
currently-disabled CI test suite (see Student A, Track 1) and an audio bug history you
should read about before touching `AudioConversationCoordinator.swift` (see
`docs/VERIFY_REC_AUDIO_FIX.md` and the git log of that file's directory — the physical-
device audio handoff was fixed and rebuilt multiple times; don't re-litigate it without
re-reading what was already tried).

## How to work

- One branch per task, one PR per task, small and reviewable — not one branch per person
  for the whole semester. Tag each other as reviewer.
- `InkyduEngine` changes: verify with `swift test` (Linux or Mac, no Xcode needed).
- `Inkydu` app-target changes: there's no local Xcode on Linux — push and let CI build,
  or use Mac/Xcode time if either of you has it. `docs/VERIFY_REC_AUDIO_FIX.md` has the
  physical-device acceptance checklist for anything audio-related; don't mark an
  audio-adjacent PR "done" off a simulator build alone.
- Anything that touches a child-facing string must go through the approved template
  library (`InkyduEngine`'s `TemplateLibrary`) — never a literal string in the app
  target. If a task needs new phrasing, add variants there, not in `StoryExperienceViewModel.swift`.
- If you're not sure whether a change violates one of `CLAUDE.md`'s invariants, it
  probably does — ask before shipping it.

## Track 1 — Engine, Content Architecture & Reliability

Owns: `InkyduEngine`, the FSM/story data model, CI, and test health. This track is more
Swift-systems-flavored: state machines, data modeling, debugging a real intermittent CI
failure.

1. **Fix the disabled CI test suite.** `.github/workflows/ci.yml` has the `InkyduTests`
   execution step commented out — it hung repeatedly in the headless CI Simulator,
   suspected to be real `AVAudioSession`/`AVSpeechSynthesizer`/`AVAudioPlayer` engagement
   with no real audio hardware present. The tests exist and mostly pass locally on a real
   device/simulator; the job is to find why CI specifically hangs (a headless-simulator
   audio quirk, a missing entitlement, something about the runner image) and re-enable the
   step for real. This is the single most valuable trust-building task available — right
   now nobody knows if new PRs silently break existing behavior.
2. **Build the `SceneFSM` + Oinky Hunt hint ladder** (`docs/ROADMAP.md` P2,
   `docs/ARCHITECTURE.md`). Replace `StoryExperienceViewModel`'s current ad hoc callback
   chain (`playCurrentPageFromStart` → `afterNarrationFinished` → `beginListening` →
   `handleTranscript` → `deliverTurnPlan` → `afterTurnPlan`) with explicit scene +
   interaction-beat state, and implement the "gentle illustration highlight" animation
   `CLAUDE.md` invariant 4 already reserves for this feature but has no implementation of
   yet.
3. **Build the story-pack architecture** (`docs/ROADMAP.md` P4). Right now
   `StoryController` hardcodes a single filename assumption and every story is a flat
   `storyN.json` plus bespoke `StoryModels.swift`/`NarrationManager` special-casing. Design
   a real manifest format (assets + FSM data + narration) so a new story is a *content*
   drop, not new Swift code, then migrate one existing story to prove it. "The Bunnyfield
   and McFluff Feud" (`docs/BunnyfieldandMcFluff.pdf`, matching the BF01–BF12 scene schema
   already described in `docs/Inkydu_Overview.md`) is the intended first migration target
   and isn't in the app as a playable story yet at all.
4. **Expand `InkyduEngine` test coverage** as the FSM and story-pack work land — the
   engine currently only proves the original invariant-1 exhaustive sweep; it should also
   cover FSM transitions and story-pack loading.
5. **Template library variant breadth.** `CLAUDE.md` invariant 1 wants *many* phrasing
   variants per `(TeacherMoveID, scene, beat)` so repeat playthroughs don't sound canned —
   audit `TemplateLibrary`'s current variant counts and fill in thin spots.

## Track 2 — Content, Polish & Store Readiness

Owns: assets, accessibility, App Store submission, and the parts of the experience a
parent/teacher/reviewer actually sees and judges. This track is more
product-and-craft-flavored: less state-machine design, more "does this feel finished."

1. **Real mascot art.** Every mascot/mouth-frame/launch/app-icon asset is currently an
   AI-generated placeholder — one pair of mouth-frame files is literally still named for
   the tool that generated it (see `docs/ASSET_REQUIREMENTS.md`, which also specifies
   exact size/format/transparency requirements for each derived asset so the eventual swap
   stays mechanical). Either commission/produce real vector art matching
   `docs/inkydu_character_reference.jpg`'s character, or at minimum replace the
   obviously-placeholder filenames and tighten the art direction.
2. **Extend read-along to every story.** Only some stories currently have word-timing
   alignment data (`Inkydu/NarrationTimings/`); the rest fall back to plain text. Generate
   alignment for the remaining stories (`scripts/generate_narration_alignments.py` already
   exists — check whether it needs adjustting for new stories or new voice lines) so
   read-along is consistent everywhere.
3. **Asset compression** (`docs/ROADMAP.md` P5). Story page images are currently
   ~1.4–1.9 MB each — fine for one story, not for seven, and the baseline hardware
   (iPhone 11 / iPad 7th gen) is memory-constrained. Establish a real target size and
   compression pipeline without visibly degrading the illustrations.
4. **App Store submission readiness.** This app is COPPA-relevant and targets Apple's Kids
   Category, which Apple reviews unusually strictly: no behavioral advertising, no
   third-party analytics/tracking SDKs, a compliant privacy nutrition label, and (for iOS
   17+) `PrivacyInfo.xcprivacy` manifests for any SDK that touches Apple's
   "required-reason" APIs — check whether the ElevenLabs/LiveKit SDKs need one. Also
   needed: real App Store screenshots/preview (on the actual full-bleed landscape UI, not
   a generic template), and a listing description that matches what the app actually does.
5. **Physical-hardware verification across the real baseline.** Everything so far has
   mostly been verified on newer devices (iPhone 12/13). `CLAUDE.md` states the target
   baseline is iPhone 11 / iPad 7th gen — get time on hardware at or below that line and
   verify performance, especially audio handoff (`docs/VERIFY_REC_AUDIO_FIX.md`) and asset
   memory pressure once Track 1's story-pack work lands more content.
6. **Accessibility pass.** Not yet audited at all: VoiceOver behavior (the app is
   voice-first for the child, but a sighted adult setting it up may use VoiceOver too),
   Dynamic Type on the one permitted text control ("Ask Inkydu") and the read-along
   caption, and reduced-motion handling for the three permitted animations.

## Shared / either person

- The audio-session bug history (`Inkydu/LiveConversation/AudioConversationCoordinator.swift`,
  `docs/VERIFY_REC_AUDIO_FIX.md`) went through several rounds before landing on a
  deterministic, manually-owned `AVAudioSession` lifecycle. If either of you touches this
  file, re-read that doc and the file's own doc comments before changing the ownership
  model again.
- Whoever finishes their track's first item first should help review the other's PRs —
  two sets of eyes on anything touching `StoryExperienceViewModel.swift` or the audio
  coordinator specifically, since both tracks eventually touch them.
