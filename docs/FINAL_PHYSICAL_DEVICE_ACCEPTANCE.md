# Final Physical Device Acceptance

## Track 2 baseline record — November 23, 2026

Status: **not run**. The owner has no baseline hardware/account setup available yet.
A paired iPhone 15 Pro Max was detected; it is not baseline acceptance evidence.
Do not enter child audio, transcripts, names, setup codes, or credentials in results.
Use an adult tester with synthetic answers. Record build commit, OS, device model,
tester, date, pass/fail, and sanitized observations. No merge or upload is performed
by this checklist.

| Required check | iPhone 11 | iPad 7th generation |
|---|---|---|
| Existing Tests 1–16 below and `VERIFY_REC_AUDIO_FIX.md` audio handoff | Not run | Not run |
| Every enabled book, repeat/back/forward, 30-minute mixed session without termination | Not run | Not run |
| Instruments Allocations/VM Tracker: record peak resident memory and whether memory recovers after returning to the library; check for jetsam | Not run | Not run |
| Wired/headphone/Bluetooth route changes, interruption, background/foreground, offline recovery | Not run | Not run |
| VoiceOver: launch, library full titles, classroom fields/Done, ready dialog, caption, all playback controls, Ask/cancel, choices, hunt target, continue mascot, end actions | Not run | Not run |
| Largest accessibility text: scroll caption/choices/dialogs; full book names; all controls reachable without overlap in both landscape directions | Not run | Not run |
| Reduce Motion before launch and toggled during a story: no pulse/fade/sparkle motion; hint remains visible | Not run | Not run |

Store screenshots and simulator tests provide layout evidence only. A privacy/account
review must resolve the live provider's actual processing before any child test.

## Existing interaction acceptance cases

This branch fixes bugs that were only ever caught by testing on a real iPad, not by
`swift test`, a simulator build, or CI. Nothing here substitutes for actually running it
on your iPhone/iPad before merging. **Do not merge this branch until every test below
has been run on a physical device.**

## Setup

1. Check out this branch and open `Inkydu.xcodeproj` in Xcode on a Mac.
2. Build to your iPhone/iPad over a real Wi-Fi connection (the live conversation
   requires internet).
3. Triple-tap the top-right corner of the story screen at any time to toggle the debug
   overlay (build version, ElevenLabs connection/agent state, audio mode, network
   status, current story/page/interaction, narration position, highlighted word index).

## Tests

**TEST 1 — Goldilocks text contrast**
Start "Goldilocks and the Three Bears." The narration card's text is clearly BLACK
except the word Sarah is currently speaking. The active word is red, bold, and slightly
larger. Check this in both system Light Mode and Dark Mode — it must look identical
either way (the storybook page itself doesn't follow system appearance).

**TEST 2 — Bunnyfield read-along**
Start "Bunnyfield VS McFluff." The read-along card appears and the active word
highlights correctly, in sync with Sarah's narration.

**TEST 3 — Mountain Music read-along**
Start "It's Mountain Music to My Ears." Same check as TEST 2.

**TEST 4 — Ordinary pages never listen**
On any page with no comprehension question, let narration finish. Expected: no
microphone activation, no spoken "I can listen if you want to talk" or "You can jump
in," no "I didn't quite hear you," and the story proceeds to the next page on its own.

**TEST 5 — Listening only after the Agent is truly ready**
Reach a page with a configured comprehension question. Sarah asks the full question.
The debug overlay's ElevenLabs/Agent state should show connecting/preparing briefly;
only once it reads ready should the mic visibly activate (blue glow on the mic icon).
There should be no window where the mic looks "on" before the Agent can actually hear.

**TEST 6 — Short answer capture: "Bear"**
Answer a question with a single short word. Expected: captured correctly, no lost
audio, no false "didn't hear you."

**TEST 7 — Short answer capture: "Bricks"**
Same as TEST 6 with a different one-word answer (Bunnyfield's brick-house question is a
good fit).

**TEST 8 — First silence**
Stay silent after a question. Expected: a patient wait (not a fast timeout), then one
gentle retry — nothing implying you did anything wrong, mic re-opens on its own.

**TEST 9 — Second silence**
Stay silent again on the same question. Expected: large, tappable fallback-choice
buttons appear. No third verbal retry attempt, and no dead end — tapping a choice
answers the question through the same logic a spoken answer would.

**TEST 10 — Ask Inkydu is obvious**
Look at the story screen without being told where the control is. The Ask Inkydu button
should be immediately noticeable — large, distinctly colored, next to the mascot — not
something you have to hunt for in a row of small icons.

**TEST 11 — Ask Inkydu basic flow**
Tap Ask Inkydu during narration. Expected: narration pauses exactly where it was (note
roughly what was being read). Ask "Why is Baby Bear sad?" (or the equivalent for
whichever story is open). Expected: a brief, correct, in-story answer in Sarah's voice,
then narration resumes from the same spot — not from the start of the page.

**TEST 12 — Story question during a comprehension question**
Reach a scheduled comprehension question. Instead of answering it, ask a real story
question (e.g. "Why is Baby Bear sad?"). Expected: the Agent answers the question, the
original comprehension question is still pending afterward, Sarah gently re-asks it, and
the page has not advanced.

**TEST 13 — Vocabulary question**
Ask "What does porridge mean?" (or an equivalent word from whichever story is open).
Expected: a short, preschool-appropriate answer.

**TEST 14 — Off-topic question**
Ask something unrelated to the story, e.g. "Why are airplanes so big?" Expected: a warm,
brief redirect back to the story — not a real answer to the off-topic question, and not
identical wording every time you try it.

**TEST 15 — Offline Ask Inkydu**
Disable Wi-Fi, then tap Ask Inkydu. Expected: a friendly local message, narration
resumes from the saved position, and the page does not restart from the beginning. Turn
Wi-Fi back on and confirm Ask Inkydu works again without restarting the app.

**TEST 16 — Extended session**
Run at least 30 voice turns across a full story (mix of scheduled questions and Ask
Inkydu). Watch for zero occurrences of: a random "didn't hear you" outside a genuine
listening turn, a stuck/never-resolving microphone, a short answer getting missed
because the listening UI showed before the Agent was ready, Sarah and the Agent talking
over each other, distorted narration audio, an answer being graded against the wrong
page, narration restarting after Ask Inkydu instead of resuming, or unreadable
(white-on-cream) Goldilocks text.

## Known gaps not verified by this checklist

- **Read-along on Bunnyfield/Mountain Music renders next to illustration text that's
  already baked into the artwork.** Both are visible at once by design (see item #17 of
  the original request) — confirm this reads as "one clearly active reading aid," not as
  visually cluttered or confusing, and adjust the card's position/opacity if it does.
- **The mascot's mouth-open/closed animation during the Agent's own spoken replies
  (Ask Inkydu, and the mid-quiz question detour) is a simple timed toggle, not real
  audio-driven sync** — it approximates "still talking," it does not track actual
  phonemes. Confirm it doesn't look obviously wrong (e.g. still animating well after the
  Agent has gone quiet).
- **The debug overlay's "Build" field shows the app's marketing/build version, not a git
  SHA** — no CI step currently injects one. Good enough to confirm "which build is this"
  against a TestFlight version number, not to pinpoint an exact commit.
