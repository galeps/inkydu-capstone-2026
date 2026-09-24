# ElevenLabs Integration Audit

Date: 2026-08-08 (session start of this work)

## 1. Repo state at audit time

- Branch: `main`, clean working tree, up to date with `origin/main` (`42717e3`).
- No `develop` branch exists on `origin` — PRs in this work target `main`, same as every
  prior PR in this repo's history.
- `ELEVENLABS_API_KEY` is not present in this shell's persistent environment; it is
  supplied by the user inline per command (matching how every prior API key in this
  session — OpenAI, the earlier ElevenLabs pre-render key — has been handled: never
  written to a file, never exported persistently, never echoed).
- No `backend/` directory exists yet. No `.env`/`.env.*` files exist or are tracked.
  `.gitignore` does not yet exclude `.env*` — needs adding.
- Secret scan (`grep` for `xi-api-key`, `sk_[hex]`, literal key assignments across
  `.swift`/`.json`/`.plist`/`.pbxproj`/`.py`/`.md`) found no committed secrets. The one
  `xi-api-key` match is the HTTP header *name* in `scripts/render-narration.py`, paired
  with a variable, not a literal key value.
- `xcodebuild` is not available in this Linux dev environment (confirmed — matches
  CLAUDE.md's stated Linux workflow). The only real `xcodebuild` in this project's
  toolchain is GitHub Actions' macOS runner (`.github/workflows/ci.yml`'s `app` job,
  `xcodebuild build -project Inkydu.xcodeproj -scheme Inkydu -destination 'platform=iOS
  Simulator,...'`). All build-success claims in this work are backed by that CI job's
  actual run, not a local claim.
- `InkyduEngine` tests: **32/32 passing** (`./scripts/test-engine.sh`, swift:6.0 Docker
  image — no local Swift toolchain needed, matches CLAUDE.md's Linux workflow).

## 2. Existing ElevenLabs voice already in use

`scripts/render-narration.py` already defines and documents the app's one voice:

```
VOICE_ID = "EXAVITQu4vr4xnSDxMaL"  # Sarah - Mature, Reassuring, Confident (premade library voice)
```

This is not ambiguous — it's the only voice referenced anywhere in the repo, chosen
earlier this session specifically to match CLAUDE.md's "calm teacher voice" description,
and used for all 361 pre-rendered narration lines already bundled in
`Inkydu/NarrationAudio/`. The live Agent conversation should reuse this exact voice for
consistency, not introduce a second one.

## 3. Confirmed: the passive ambient microphone system is still fully wired into production

This is the actual, present-day cause of "narration randomly pauses" / unexpected "I
didn't hear you" — verified by reading the current code, not assumed:

- `MicManager.startSpeechMonitor` (`Inkydu/MicManager.swift:72`) is a passive RMS
  (root-mean-square audio level) voice-activity detector with an adaptive noise floor
  (`speechMonitorNoiseFloor`, `speechMonitorMinimumTriggerLevel = 0.02`,
  `speechMonitorNoiseMultiplier = 1.9`, `speechMonitorRequiredHits = 5`). It has no real
  speech/non-speech discrimination — it fires on "loud enough, for long enough," which
  includes room noise, HVAC, or the device's own narration bleeding back through the mic
  (no echo cancellation is active — that was tried and reverted earlier this session
  after it caused audio distortion, see commit `9483935`).
- `StoryExperienceViewModel.armHandsFreeMonitor` (`Inkydu/StoryExperienceViewModel.swift:549`)
  arms this monitor constantly and by default: immediately when a page's main narration
  starts (`playCurrentPageFromStart` → `armHandsFreeMonitor(for: page)`, 0.35s after
  narration begins — i.e. *while narration is actively playing*), after every prompt,
  after every unclear-speech retry, and after every turn-plan resolution. There are 9
  separate call sites.
- When it fires, `handleHandsFreeSpeechDetected` → `beginListening(source: .ambientMonitor)`
  pauses/stops narration and starts real `SFSpeechRecognizer` capture — with no
  confirmation that a child actually intended to speak. A false trigger (background
  noise, someone else talking, the room's own echo) produces exactly the symptom
  reported: narration cuts out, the app "listens," gets nothing usable, and eventually
  speaks a "didn't hear you" line — even though nobody was talking to it.
- This is architecturally exactly what the task spec describes removing: "passive RMS
  speech monitor active during narration," "armHandsFreeMonitor," "ambientMonitor,"
  "microphone/listening activated on pages without a genuine interaction." Confirmed
  present, not assumed.

## 4. Other audio-session facts already established this session (not re-litigated here)

- `NarrationManager` (`Inkydu/NarrationManager.swift`) plays pre-rendered
  `Inkydu/NarrationAudio/*.mp3` files via `AVAudioPlayer` when a bundled file matches a
  SHA-256 hash of the exact text about to be spoken, falling back to live
  `AVSpeechSynthesizer` otherwise. This narration pipeline is correct and stays as-is —
  it is explicitly not to be touched by this ElevenLabs work per the task spec ("Do NOT
  regenerate fixed story narration through ElevenLabs at runtime").
- `MicManager`'s two `AVAudioSession` configuration methods
  (`configureSpeechMonitorAudioSession`, `configureRecognitionAudioSession`) and
  `NarrationManager.configureAudioSessionForSpeech` all independently call
  `AVAudioSession.sharedInstance().setCategory(...)` — three different owners
  reconfiguring the same shared session with no coordination. This is the second half of
  "multiple components reconfiguring AVAudioSession" from the spec, confirmed present.

## 5. Story catalog / library state

`Inkydu/StoryCatalog.swift` currently has 7 entries:

| id | title | isAvailable |
|---|---|---|
| story | Bunnyfield VS McFluff | true |
| story2 | Goldilocks and the Three Bears | true |
| story3 | Little Red Riding Hood | false (no art yet) |
| story4 | The Three Little Pigs | false (no art yet) |
| story5 | The Tortoise and the Hare | false (no art yet) |
| story6 | The Three Billy Goats Gruff | false (no art yet) |
| story7 | It's Mountain Music to My Ears | true |

`Inkydu/ContentView.swift`'s `LibraryShelf` was fixed earlier this session (commit
`5ae8ede`, merged) — it is now a `ScrollView` + `LazyVGrid` that filters to
`isAvailable` entries only. story3-6 genuinely have no illustration assets yet (verified:
no `story3_page*`/etc. imagesets exist under `Assets.xcassets`), so they are correctly
absent, not a bug. This audit does not re-open that decision; it's already fixed and
merged.

**Deviation from the task spec's §26 instruction to show incomplete stories as "Coming
Soon" cards:** not implemented in this pass — the repo owner's explicit, later
instruction (given after the scrolling bug was found) was to hide unavailable stories
entirely, not show them as "Coming Soon." Flagging the discrepancy here rather than
silently picking one.

## 6. Existing tests

`InkyduEngine/Tests/InkyduEngineTests/`: `TemplateLibraryCoverageTests`,
`TemplateLibrarySelectFallbackTests`, plus classification/safety-bypass tests — all pass,
32/32. No existing tests cover `MicManager`/`NarrationManager`/`StoryExperienceViewModel`
(no test target exists for the `Inkydu` app target at all — iOS app-target unit tests
would need a real Xcode test scheme, which this Linux environment cannot run locally;
only CI's simulator build job exercises the app target, and it does not run tests, only
`xcodebuild build`).

## 7. Proposed changes (this work)

1. Feature-flag and disable the ambient monitor by default
   (`FeatureFlags.experimentalHandsFreeBargeIn = false`), remove it from the default
   "Ask Inkydu" / scheduled-question flow.
2. Add `AudioConversationCoordinator` with the three mutually-exclusive modes
   (`idle` / `localPlayback` / `elevenLabsConversation`) as the one authoritative owner
   of `AVAudioSession` transitions.
3. Add explicit `StoryConversationState` enum; view renders state, does not decide
   progression.
4. Add `backend/` (FastAPI) holding `ELEVENLABS_API_KEY` server-side, exposing
   `GET /health` and `GET /api/elevenlabs/signed-url` — the API key never ships to the
   iPhone.
5. Add official ElevenLabs Swift SDK via SPM; `ElevenLabsConversationProvider` behind an
   `InkyduLiveConversationProvider` protocol.
6. Wire an "Ask Inkydu" mic button: pause narration → mute/idle → live conversation →
   agent responds → mute → resume narration. Scheduled comprehension questions keep the
   existing deterministic `InkyduEngine` evaluation path untouched — see decision in
   §18 of the task spec, resolved below in `docs/ELEVENLABS_AGENT_CONFIG.md`.
7. Fallback choice UI for repeated silence/network failure, wired into the same
   deterministic evaluation pipeline as spoken answers.
8. Tests (mocked provider) for the mutual-exclusion and stale-callback-cancellation
   invariants.

Continued in `docs/ELEVENLABS_AGENT_CONFIG.md` and
`docs/ELEVENLABS_PRIVACY_CONFIGURATION.md` once the current ElevenLabs Agents API/SDK
have been verified against live documentation (next step — not guessed from memory).
