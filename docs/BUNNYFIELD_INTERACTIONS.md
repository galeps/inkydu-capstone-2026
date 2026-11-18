# Bunnyfield interaction audit — November 14, 2026

All twelve pages now enter an observation/prediction or existing quiz beat after
narration. New observations resolve `StoryComment` identifiers through the approved
engine template library (three variants each). Silence on an observation continues
without quiz retries or an answer reveal. A verified hunt follows where the current
illustration actually contains Oinky.

Coordinates below were checked by inspecting the bundled 1602 × 630 JPEG spreads.
They refer to the full uncropped illustration, not a device screenshot.

| Page | First beat | Hunt center (x, y) | Illustration evidence |
|---|---|---|---|
| 1 | Families observation | — | No pig visible on the cover. |
| 2 | Loud/quiet quiz | — | No pig visible in the town scene. |
| 3 | Missing-pig prediction | — | Only a drawing of a pig on the missing sign; not Oinky himself. |
| 4 | Calming observation | .957, .817 | Oinky peeking in from the right edge. |
| 5 | Carrots quiz | .909, .675 | Oinky behind the bushes beside Billy Bob. |
| 6 | Feelings observation | .810, .403 | Oinky above the distant bush to the right of the bridge. |
| 7 | Prediction | .602, .896 | Oinky peeking over the fence near the bottom center. |
| 8 | Garden/sand observation | .915, .658 | Oinky to the right of the tree trunk. |
| 9 | Oinky quiz | .730, .640 | Oinky behind the foreground bushes. |
| 10 | Resolution observation | — | No pig visible among the two families. |
| 11 | Friends/truce quiz | — | No pig visible among the celebrating bunnies. |
| 12 | Favorite-part reflection | .906, .326 | Oinky in the bushes near the upper right. |

Pages 1, 2, 3, 10, and 11 need revised illustrations before their hunts can be enabled.
Do not label an empty location as a target. When artwork changes, recheck normalized
coordinates and run the story-pack and iOS interaction tests.

The hunt gives one highlight, then a mascot continuation opportunity, then automatically
continues on silence. Picture taps and spoken discoveries use the same progression.
Captions clear during hunts so they do not cover targets. Pausing a prompt preserves its
target; navigation cancels the old hunt. A safety escalation bypasses the hunt.

Physical acceptance still needs phone and iPad checks for target reachability, especially
the right-edge target on page 4 near the fixed mascot, VoiceOver, speech capture,
Bluetooth, and interrupted playback. Simulator tests establish state progression, not
physical microphone or touch usability.

The 21 new comment variants are explicitly listed among the 35 pending recordings in
`Inkydu/NarrationAudio/pending.json`; local speech synthesis is used until those fixed
lines are rendered. Narration text and its 51 enabled-page alignments were not changed.
