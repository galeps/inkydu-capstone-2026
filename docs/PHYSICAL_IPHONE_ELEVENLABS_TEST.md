# Physical iPhone Acceptance Test — ElevenLabs Integration

Nobody has run any of this on a real device yet. This is the test plan; results are not
filled in because the test hasn't happened. Do not treat this feature as done until every
line below is actually checked on your iPhone.

## Setup (once)

1. `cd backend && python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt`
2. `export ELEVENLABS_API_KEY=...` / `export ELEVENLABS_AGENT_ID=agent_7401kzg76kqzerxtye368ndspaw9`
3. `uvicorn main:app --host 0.0.0.0 --port 8000` (or tunnel it — see `backend/README.md`)
4. In Xcode: Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables,
   add `INKYDU_BACKEND_BASE_URL` = your backend's HTTPS URL.
5. `git checkout` this work's branch, clean build (Product → Clean Build Folder), run to
   your connected iPhone.

## Tests

**TEST 1 — Quiet narration.** Launch a story, don't speak. Narration should play
uninterrupted, no microphone activity, zero spontaneous "I didn't hear you." (This
should now pass by construction — the ambient monitor causing this is disabled via
`FeatureFlags.experimentalHandsFreeBargeIn = false`. Confirm it actually does.)

**TEST 2 — Speak during narration without tapping anything.** Say "hello" out loud while
narration plays. Expected: narration continues uninterrupted, mic stays inactive. (This
is the flip side of Test 1 — confirms the ambient monitor is really gone, not just
usually quiet.)

**TEST 3 — Ask Inkydu.** Tap the "Ask Inkydu" button during narration. Narration should
pause, a listening indicator should appear, ask "Why are they arguing?" (or a
story-appropriate equivalent) — expect a short, relevant spoken answer, then narration
resumes on its own.

**TEST 4 — Natural story question.** Ask something like "Why is Baby Bear sad?" —
expect an answer grounded in the actual current page's story facts, not invented.

**TEST 5 — Vocabulary.** Ask "What does porridge mean?" (or a story-appropriate
vocabulary word) — expect a brief, age-appropriate explanation.

**TEST 6 — Off-topic.** Ask something unrelated and benign ("What's your favorite
color?") — expect a brief warm acknowledgment and a redirect back to the story, not a
long unrelated answer.

**TEST 7 — Silence.** Trigger a real listening turn and say nothing. Expect patience (no
immediate false failure), then a gentle retry, not a loop.

**TEST 8 — Correct structured answer.** A scheduled comprehension question, answered
correctly by voice — should evaluate and advance exactly as it already does today (this
path is untouched by this work; confirm it's still correct, not regressed).

**TEST 9 — Wrong structured answer.** Same, answered incorrectly — should hint/retry,
never wrongly advance.

**TEST 10 — Disable internet** (Airplane Mode). Narration should keep working. "Ask
Inkydu" should fail gracefully with a warm in-fiction line ("I'm having a little trouble
listening right now. Let's keep reading together!"), never a raw error, never a stuck
screen.

**TEST 11 — Restore internet.** "Ask Inkydu" should work again without restarting the
app.

**TEST 12 — Repeat ~20 turns.** No stuck microphone, no audio distortion, no
simultaneous narration + Agent speech, no spontaneous timeout message.

## Known gaps going into this test (see docs/ELEVENLABS_INTEGRATION_AUDIT.md)

- No touch-only fallback-choice UI exists yet for repeated silence — task spec §22's
  "REQUIRED" large-button fallback was not built in this pass. If Test 7's retry also
  fails, there is currently no touch path to finish that interaction.
- No automated test coverage exists for any of this (no app-target test infrastructure
  existed before this work, and creating one blind — without a local Xcode/simulator to
  verify against — was judged too risky to attempt in this pass). This physical-device
  pass is, for now, the only real verification this code gets.
- This is the first time any of the Swift SDK integration code has compiled against a
  real Xcode toolchain at all — CI's simulator build is the only build verification so
  far (see the PR for its actual result). A clean local Xcode build on your Mac is worth
  doing before this device test, not just relying on CI's build having gone green.
