# Track 1 implementation — November 18, 2026

This maps to the five numbered Track 1 items in Capstone Roadmap.pdf. The owner now
requests feature-branch sharing for team review, leaving `main` unchanged.
Implementation and local evidence are distinguished from remote
CI execution, physical-device acceptance, and pending content recordings.

| Worksheet number | Delivered | Verification / limit |
|---|---|---|
| **1. Fix disabled CI tests** | App tests execute with simulated narration and fake audio hardware; the test host avoids production audio. Simulator boot is awaited. Seven hunt pages are checked separately instead of combining seven timed sequences into one test. `check-track1.sh` runs the local checks without pushing or contacting a live voice agent. | Local test results below. The GitHub workflow is enabled but has not been executed remotely; remote results are pending publication. |
| **2. SceneFSM + Oinky Hunt** | `SceneFSM` now owns narration-to-prompt progression, answer and silence counts, bounded retries and clarification turns, answer reveals, choices, hunt hints, fallback expiry, replay, safety bypass, and continuation. It returns typed effects for the host to perform. | The app no longer has `afterTurnPlan`, `deliverTurnPlan`, `scheduleAutoAdvance`, per-page attempt dictionaries, or separate retry/hunt/advance timers. Existing seven hunts remain enabled; no new pig artwork is required under current scope. |
| **3. Story-pack architecture** | All seven books load through validated manifests. Tests prove that an additional content-only book can load without a new Swift branch. Validation rejects unsafe artwork references, blank questions/answers, equivalent duplicate choices, and invalid hunt coordinates even if another target overrides them. | Seven bundled packs load; three available packs / 51 pages pass resource checks. Four unfinished books remain hidden by owner choice. |
| **4. Engine coverage** | Added portable reducer tests and app integration regressions covering wrong answers, genuine silence, unavailable input, question detours, duplicate/stale events, same-page replay identity, mute, interrupted narration, safety, and bounded recovery. | The scene FSM stores only finite state and counters and never receives child utterances. SDK/AVAudioSession ownership is unchanged. Physical audio acceptance remains Track 2 work. |
| **5. Template breadth** | The template audit covers 63 populated buckets and 199 line identities; every populated bucket has at least three variants. This refactor adds no new spoken lines. | The variant minimum is enforced in engine tests and the local check script. The existing 44 missing Sarah recordings remain explicitly inventoried and use local TTS. |

## Scene execution boundary

The engine consumes events and returns `speak`, `listen`, `evaluate`, `wait`, `showChoices`,
`replayPage`, and `advancePage` effects. Audio callbacks and timers only report their
completion. Each scene has a unique token and revision; stale completions cannot
change a replayed page, another page, a newer reply, or a resumed interaction.

The view model still contains transport code for microphone readiness, speech playback,
and the separate Ask Inkydu connection lifecycle. That code does not decide scheduled
question retries or scene progression. The retained `afterNarrationFinished` and
`beginListening` methods are event-reporting seams used by tests, not callback chains.

Ask Inkydu suspends scene work and preserves prerecorded audio position. A safety
response bypasses the pending question/hunt and does not restore interrupted narration.
The child's silence budget starts after actual listening readiness, while the transcript
inbox is subscribed before microphone unmute. Prompt visibility is synchronized with
prompt playback so pause cannot accidentally replay a newly starting hunt.

## Reproduce locally

```sh
bash scripts/check-track1.sh
```

The script prints a temporary results directory containing the iOS `.xcresult` bundle
and the machine-readable template audit. It runs the same iOS test script used by the
configured GitHub workflow, plus engine, enabled-content, and alignment checks. It does
not generate assets, render voice lines, deploy services, push commits, or publish apps.

To choose another installed simulator, set `INKYDU_SIMULATOR_ID`. `test-engine.sh`
uses native Swift when present and retains a Swift 6.0 Docker fallback. The complete
check script requires Mac/Xcode for the iOS portion.

## Verification

Local acceptance passed on November 18, 2026:

- 65 engine tests and 108 app tests, including all seven separately tested hunts.
- Three enabled packs / 51 pages pass the resource audit.
- All 51 enabled-page alignments match their current narration.
- 63 populated template buckets have at least three variants (199 line identities).
- The iOS build reports zero Swift source warnings or errors.
- The final unsigned Release build succeeded for the simulator; no archive was uploaded.

Results were produced by `bash scripts/check-track1.sh`; the current test bundle is
in the temporary `inkydu-track1.hp4tLO` results directory printed by that run.
Additional verification details are recorded in [release readiness](RELEASE_READINESS.md). GitHub Actions itself
remains unverified pending feature-branch publication; simulator results do not certify
physical microphone reliability or classroom accessibility.
