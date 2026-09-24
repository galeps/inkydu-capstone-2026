# Physical iPhone Demo Acceptance Test

Results are intentionally blank — nobody has run this on a device yet. Do not treat this
feature as done until every line below is checked for real.

## Setup

1. `git checkout feat/final-demo-experience`, clean build (Product → Clean Build
   Folder), run to your connected iPhone.
2. No backend, no environment variables, no tunnel needed for this build — the app
   connects directly to the public demo Agent (`InkyduDemoConfiguration
   .elevenLabsAgentID`). Confirm you did NOT set `INKYDU_BACKEND_BASE_URL` in your
   scheme; it isn't used by the active `.publicAgent` connection mode.

## Tests

1. Open Library — only Bunnyfield, Goldilocks, and Mountain Music appear.
2. Ordinary page with no interaction — no microphone activity, no "I didn't hear you."
3. Scheduled interaction — Sarah completely finishes asking the question, then
   listening begins (not before).
4. Correct spoken answer — warm response, correct local progression.
5. Wrong spoken answer — no advance, warm retry.
6. Stay silent through a listening turn — one gentle retry, not an immediate failure.
7. Stay silent again — large fallback choice buttons appear; tapping one continues the
   story correctly.
8. During narration, tap "Ask Inkydu" — narration pauses (does not restart), ask "Why
   is Baby Bear sad?" (or a story-appropriate equivalent) — expect a short, grounded,
   Sarah-voice answer, then narration resumes from where it paused, not from the start
   of the page.
9. Ask an unrelated question ("Why are airplanes so big?") — expect a warm
   acknowledgment and redirect, not a real answer.
10. Turn on Airplane Mode — narration and structured interactions (via fallback
    choices) still work; no raw network error is ever shown.
11. Restore connectivity — "Ask Inkydu" works again without restarting the app.
12. Repeat ~20-30 interactions — no stuck microphone, no audio distortion, no
    simultaneous Sarah + Agent speech, no spontaneous "I didn't hear you."

## Known gaps going into this test — read before reporting a "bug"

These are real, deliberately-scoped-out gaps from this pass, not device-test findings:

- **Word-by-word read-along highlighting with real ElevenLabs forced alignment was not
  built.** This is a large, separate feature (generating and bundling alignment JSON for
  every pre-rendered line, plus a new `ReadAlongTextView`) that wasn't attempted in this
  pass given the time available — text does not visually highlight per word yet.
- **Goldilocks does not yet have an app-rendered story-text overlay.** Same reason —
  scoped out, not attempted.
- **Scheduled comprehension questions still use Apple's on-device `SFSpeechRecognizer`
  (via `MicManager`), not ElevenLabs.** The spec asked for a single unified voice
  pipeline; this pass kept the existing, already-working deterministic evaluation path
  for structured questions rather than risk rewriting it blind (no local
  Xcode/simulator to verify against). Only "Ask Inkydu" uses ElevenLabs. This is a real,
  known architectural split, not an oversight.
- **No new automated test target was created.** No app-target test infrastructure
  existed before this work; creating one without a local simulator to verify against was
  judged too risky.
- **Exact-position pause/resume for Ask Inkydu was fixed in this pass** (a real bug:
  narration was being fully stopped rather than paused, so resume silently did nothing)
  but has not been confirmed on a real device — this is exactly what test 8 checks.
