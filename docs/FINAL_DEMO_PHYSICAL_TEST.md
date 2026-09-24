# Final Demo Physical Test — `fix/final-ask-inkydu-flow`

**Update:** both of the API-key-gated steps below have now been completed and pushed to
this branch (commit `6e125bf`) — you do NOT need to run either script yourself:

1. ~~`scripts/update_agent_system_prompt.py`~~ — **done.** The live Agent's system
   prompt now includes story-so-far grounding and the no-spoiler rule; applied and read
   back to confirm the change took effect.
2. ~~`scripts/render-narration.py`~~ — **done.** All 8 previously-missing
   `patientRetry`/`connectionTrouble` fallback lines are now pre-rendered in Sarah's
   voice and committed to `Inkydu/NarrationAudio/`. This was a confirmed (not
   hypothesized) contributor to the Samantha-voice fallback you heard on device — it
   should no longer occur for these lines specifically.

Also verified directly against the live Agent (not assumed): voice `EXAVITQu4vr4xnSDxMaL`,
LLM `gpt-4o-mini`, ASR `scribe_realtime`, 15s turn timeout, and `enable_auth: false`
(required for the app's no-backend public-agent connection) — nothing had drifted from
what was previously documented.

## Setup

1. Check out this branch and open `Inkydu.xcodeproj` in Xcode on a Mac.
2. Run the two scripts above with your `ELEVENLABS_API_KEY`.
3. Build to your iPhone/iPad over real Wi-Fi.
4. Triple-tap the top-right corner of the story screen to toggle the debug overlay at
   any time.

## Tests

**TEST 1 — Exactly one control**
Open Bunnyfield. Only ONE microphone-related child control is visible anywhere on the
story screen: a large rounded button reading **"Ask Inkydu"**. No second icon-only mic
button anywhere in the bottom row.

**TEST 2 — Ordinary page never listens**
Don't touch anything. Let Sarah read. Expected: mic OFF, no automatic listening, no "you
can jump in," no "I can listen...", no random trouble message. The "Ask Inkydu" button
stays visible throughout, unpressed.

**TEST 3 — Read-along is compact**
Confirm the read-along caption is a small lower-third strip (not covering a large part
of the illustration), shows one sentence at a time, and stays synchronized to Sarah's
voice.

**TEST 4 — Ask Inkydu basic flow**
Tap "Ask Inkydu". Expected sequence: Sarah pauses exactly where she was → button reads
"Getting ready..." → button reads "I'm listening!" (only once ElevenLabs is actually
ready — there should be no moment where it says listening but doesn't hear you).

**TEST 5 — Natural question**
Ask "Why are Billy Bob and McFluff fighting?" (or the equivalent for whichever story is
open). Expected: correct, brief Sarah-voice response, then narration resumes at the
exact paused position — not from the start of the page.

**TEST 6 — Earlier-page memory**
On Goldilocks, after reading several pages, ask about something that happened earlier
(e.g. "why did Goldilocks eat the porridge?" once you're past that page). Expected:
correct answer, grounded in what was actually said earlier.

**TEST 7 — No future spoilers**
On page 4, ask about an event you know happens later (e.g. something from page 9).
Expected: no spoiler — a brief, warm "we haven't gotten there yet" redirect, phrased
differently than a plain refusal.

**TEST 8 — Vocabulary question**
Ask "What does porridge mean?" Expected: a brief, useful preschool-level answer.

**TEST 9 — Off-topic redirect**
Ask "Why are airplanes so big?" Expected: a brief, warm redirect back to the story — not
a real answer to the question, not identical wording every time you try it.

**TEST 10 — Scheduled comprehension question still works**
Reach a page with a real configured question. Expected: Sarah asks it, mic opens
automatically (no tap needed), your spoken answer is graded locally, retry/hint/advance
behaves as before.

**TEST 11 — Silence on an ordinary page**
Say nothing on a page with no question. Expected: literally nothing happens — no
prompt, no mic, no message.

**TEST 12 — Offline Ask Inkydu**
Turn off Wi-Fi, then tap "Ask Inkydu". Expected: no pretend-listening, a brief Sarah
fallback line (this should now actually be Sarah's voice, not Samantha — if you hear
Samantha, check the debug overlay for a fallback warning and report it, since the known
missing-audio cause was fixed), narration resumes from the saved position — never a
restart.

**TEST 13 — Recovery**
Turn Wi-Fi back on. Tap "Ask Inkydu" again. Expected: works normally, no app restart
needed.

## If ElevenLabs still doesn't connect

Open the debug overlay and tap **"Test ElevenLabs Connection"** — it isolates the
connection from all story/narration logic and shows the exact sanitized error (e.g.
"Local Network permission is required", "Authentication failed", "Agent did not join in
time"). Report that exact string; it tells us precisely which stage failed, rather than
guessing again.

One likely fix already applied in this branch: `NSLocalNetworkUsageDescription` was
completely missing from Info.plist. The ElevenLabs SDK's WebRTC layer (LiveKit) needs
local-network access for connection negotiation even for a "public" cloud agent: without
this permission string declared, iOS can silently restrict that access. If a "Local
Network" permission *prompt* now appears on first launch after this branch and you deny
it, connections will keep failing — check Settings → Inkydu → Local Network is enabled.
