# Physical acceptance test: definitive LiveKit audio fix

Verifies the fix for the physical-iPad microphone failure:

```
AURemoteIO.cpp: AUIOClient_StartIO failed (561145187)
AVAudioEngineGraph.mm: Start: PerformCommand(*ioNode, kAUStartIO...) error 561145187
ElevenLabs: Failed to enable microphone
io.livekit.swift-sdk Code=801 Audio Engine Error
Audio engine returned error code: -3001
```

`561145187` decodes as the FourCC `!rec` (Apple's `cannotStartRecording`). This is
solved **only** by repeated physical-device runs succeeding — a green CI build or
simulator run proves the code compiles and the state machine behaves correctly, not
that the physical microphone actually starts. Do not consider this fixed until every
step below passes on the real device.

## Prerequisites

- A current build containing this fix (it originally landed on `fix/definitive-livekit-audio`)
  installed via TestFlight. Re-run this checklist for any change that touches
  `AudioConversationCoordinator.swift`, `AudioHardwareController.swift`, or the narration/
  microphone handoff in `StoryExperienceViewModel.swift`.
- The iPad used for the original physical failure report.

## Steps

1. **Force quit** the app completely (swipe up / remove from app switcher).
2. **Launch fresh.**
3. Open the **DEBUG overlay** (triple-tap the top-right corner of the story screen).
4. Run **"Test Audio Input"** five consecutive times.

   Expected every time:
   - `PASS — Microphone permission`
   - `PASS — Configure playAndRecord/voiceChat + confirm input route`
   - `PASS — LiveKit engine running`
   - `PASS — Stop LiveKit local recording`
   - `PASS — Restore local playback session`

   **Zero** occurrences of `!rec`, `561145187`, or `-3001` in any line.

   If this fails: the problem is local iOS/LiveKit audio configuration on this
   device, independent of ElevenLabs — do not proceed to step 5 until it passes.

5. Start **Bunnyfield** (or any available story).
6. Tap **"Ask Inkydu."**
7. Ask a question out loud.
8. Let Sarah/the Agent answer, then let narration resume on its own.
9. Repeat step 6–8 (**Ask Inkydu, ask a question, let it resolve**) **20 times**
   across multiple pages, including at least once on the same page back-to-back
   (the specific "first conversation works, second fails" regression this fix also
   targets).

   **Zero** occurrences across all 20 attempts of:
   - `561145187`
   - `!rec`
   - `-3001`
   - "Failed to enable microphone"

   Watch the debug overlay's **"Audio session"** line during each attempt — it
   should read `cat=PlayAndRecord mode=VoiceChat isInputAvailable=true` with a
   non-empty `routeIn` while a conversation is active, and revert to
   `cat=Playback mode=SpokenAudio` once it ends.

10. Perform **10 additional structured-question turns** (a scheduled comprehension
    question during normal story reading, not "Ask Inkydu") — same zero-failure bar.
11. **Background the app, then foreground it again**, and repeat one Ask Inkydu
    attempt — confirms the fix survives an app lifecycle transition, not just a
    fresh launch.
12. If available: **plug in or unplug headphones / switch Bluetooth audio** mid-story,
    then repeat one Ask Inkydu attempt — confirms a real route change doesn't corrupt
    audio ownership (the debug overlay's route fields should update; the app must not
    force the built-in mic when a valid external route is active).

## Reporting a result

For any failure, capture:
- The exact debug overlay screenshot at the moment of failure (all fields visible).
- The exact Xcode/Console log lines around the failure, if available.
- Which step (1–12) failed and which repetition number (e.g. "attempt 14 of 20").

A pass requires **all 12 steps** to complete with zero occurrences of the error
signatures listed above.
