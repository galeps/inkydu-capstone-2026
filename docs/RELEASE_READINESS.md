# Release readiness — November 30, 2026

This is an engineering status report, not an assertion of App Store acceptance,
COPPA/FERPA compliance, or verified physical-device audio performance.

## Implemented

- App tests are configured to execute in CI with simulated narration and fake microphone hardware. The
  test host does not launch production audio. Main-actor XCTest methods are async to
  avoid a reproduced Swift runtime deinitialization crash on this Xcode simulator.
- Ask Inkydu and mid-question detours select approved engine templates locally.
  LiveKit output is disabled **before** the ElevenLabs connection starts. Remote agent
  audio/state does not select a reply, grade an answer, or advance a scene.
- Safety handling precedes intent/answer matching. Session metadata retains no raw
  child utterance history. Provider-side retention remains a separate unresolved item.
- The existing blue penguin now provides local, approved spoken guidance on launch,
  library, classroom setup, and ending screens. Guide taps never connect a provider or
  open a microphone; tapping again stops the help. Story-screen Ask Inkydu remains
  the story conversation entry point.
- Portable scene state and validated content packs are integrated into the app. All
  seven books migrated. All 12 Bunnyfield pages have an approved comment or quiz beat;
  seven pages have visually verified hunt targets (4–9 and 12). Hunt prompts preserve
  their targets through pause/resume, captions clear during hunts, and silence reaches
  one highlight, the mascot fallback, then automatic continuation.
- Story illustrations compressed from 72,529 KiB to 20,287 KiB (51 images, about 72%
  smaller). Opaque illustrations use JPEG quality 0.88, maximum 2048 pixels. Transparent
  mascot art is preserved. Mouth/launch asset filenames are now neutral.
- VoiceOver labels, Dynamic Type for Ask Inkydu, reduced-motion mascot handling,
  validated timing data, and plain-caption fallback are implemented. No progress dots
  or production-accessible debug overlay remain on the story screen.
- The signed-URL backend uses single-use adult enrollment, revocable installation
  credentials, five-minute access sessions, and shared SQLite rate limits. Credential
  hashes are stored on the server; installation credentials stay in the device-only
  Keychain. The library has an adult connection sheet. Release builds require private
  signed URLs; the development demo remains available in unenrolled debug builds.
  Provider URL validation, redirect rejection, no-cache responses, and an unprivileged
  container with a persistent auth volume are implemented. See `../backend/README.md`.

## Work requiring content, credentials, review, or hardware

| Item | Current evidence / next step |
|---|---|
| Four unfinished stories — deferred by owner | Keep them hidden. New artwork/storyboards and their 48 alignments are outside the current scope. |
| Sarah voice coverage | 44 approved lines lack recordings (35 previously pending plus 9 navigation-guide lines). `NarrationAudio/pending.json` lists exact text/hashes. They use local TTS until rendered. No ElevenLabs key was available in this session. |
| Bunnyfield hunts — existing art retained | Keep seven verified hunts on pages 4–9 and 12. No new pig insertions are requested. Oinky is separate from Inkydu, the app-wide penguin guide. |
| Mascot — owner selected | Keep the existing blue penguin as Inkydu. No redesign or replacement is requested. |
| Baseline-device acceptance | Run `VERIFY_REC_AUDIO_FIX.md` on physical hardware, including iPhone 11 / iPad 7th generation, offline recovery, headphones/Bluetooth, background/foreground, repeated questions, hunt taps, and memory pressure. Simulator tests do not prove physical microphone reliability. |
| Accessibility acceptance | Verify VoiceOver order/actions, large accessibility text sizes, reduced motion, and control reachability on both phone and iPad. Automated tests do not certify this experience. |
| Provider privacy | Reverify live recording/transcript/PII deletion and actual zero-retention behavior. Historical provider settings are documented in `ELEVENLABS_PRIVACY_CONFIGURATION.md`; this session did not access or change that account. |
| App privacy disclosure | App manifest declares no tracking and no direct required-reason API use. The cached ElevenLabs and LiveKit SDKs both already contain `PrivacyInfo.xcprivacy` with system-boot-time reasons. Review the final archive's privacy report and actual provider processing before filling the collection disclosures/nutrition label. Collection declarations are intentionally not invented here. |
| Wider deployment | Device enrollment, session issuance, revocation, rate limits, Keychain storage, and the release private-agent path are implemented. Provision HTTPS hosting, a private agent, server secrets, and a private persistent auth volume; enroll physical installations and verify provider processing. SQLite deployment supports one host with shared local storage; multiple hosts need a shared transactional store. No live deployment was performed. |
| Store submission | Listing draft is in `APP_STORE_LISTING_DRAFT.md`. Native phone/13-inch iPad screenshot candidates and reviewer notes are prepared. Final approval, privacy/support URLs, age/category disclosures, signing, and submission require the owner's account and review. No app was uploaded or submitted. |

## Local verification

- Engine: 65 tests passed on this Mac after the Track 1 reducer and pack-validation update.
- iOS: 111 tests passed on iPhone 17 Pro Max / iOS 26.3 after the Track 2 update.
  Coverage includes each verified hunt page, engine-owned retry/reveal/choice policy,
  microphone readiness timing, interrupted narration, safety bypass, and stale work.
  The earlier 91-test baseline also passed on the iPad (A16) simulator. No real
  microphone or provider was used.
- Release: the final Track 1 update passed an unsigned simulator Release build
  for arm64 and x86_64 with the
  iOS 17 deployment target. This is not a signed device archive or TestFlight upload.
- Backend: 16 tests passed using temporary databases and mocked provider responses,
  covering single-use enrollment races, expiry, revocation, credential separation,
  rate-limit sharing/recovery, malformed upstream URLs, and network errors. No live
  agent/account was contacted.
- Enabled content: 3 packs / 51 pages pass asset, audio, and timing checks. All 51
  alignment transcripts match the current narration text.
- Template audit: 63 populated buckets, all with at least three variants; see
  `TEMPLATE_VARIANT_AUDIT.md`.
- Visual review: caption reserves space beside Ask Inkydu to prevent overlap. The
  checked-in simulator capture is development material, not a final Store screenshot.
  The final caption-layout change also passed a fresh iOS simulator build.
- Source/project checks: Python compilation, shell syntax, property-list validation,
  and `git diff --check` passed.

GitHub Actions itself has not been run from this workspace, and no branch was pushed.
GitHub login was verified November 18; account `galeps` has read-only repository access.
The owner now requests feature-branch sharing, leaving main unchanged; write access
remains outstanding. Simulator coverage is not physical-device audio or accessibility acceptance.
Prerecorded narration preserves its playback position through local template replies.
If on-device speech synthesis was in use, it restarts the interrupted line because the
synthesizer is stopped before microphone handoff.

## Checks

```sh
swift test --package-path InkyduEngine
bash scripts/test-ios.sh
python3 -m unittest discover -s backend -v
python3 scripts/audit-content.py
python3 scripts/generate_narration_alignments.py --check --available-only
```

Backend tests require `backend/requirements.txt` installed. Production asset checks:

```sh
python3 scripts/audit-content.py --release
python3 scripts/render-narration.py --check
python3 scripts/generate_narration_alignments.py --check
```

These stricter checks report the known unfinished assets. Do not mark them green by
adding fake alignments, silently dropping missing audio, or enabling books with absent art.

## November 17, 2026 — compiler warning cleanup

- Immutable timing policy, narration style, and backend connection values explicitly
  opt out of the app target's default MainActor isolation. Pure URL validation and
  request transport can be called by the backend session actor safely.
- SDK, audio-notification, and network callbacks explicitly capture weak references
  when entering MainActor tasks. Audio-session ownership and handoff order are unchanged.
- Rotation uses the supported view-controller orientation update method followed by
  scene geometry updates; the deprecated rotation call was removed.
- Simulator tests wait for boot completion before launching the test host.
- A fresh normal-configuration build reported zero Swift source warnings/errors, and
  all 95 iOS tests passed on the iPhone simulator. The App Intents metadata tool still
  reports that no AppIntents dependency exists; the app does not implement App Intents.
  This verification does not assert a full Swift 6 language-mode migration or physical
  audio acceptance.

## November 18, 2026 — Track 1 completion

See [the numbered Track 1 report](TRACK1_COMPLETION.md). The scene reducer now owns
scheduled narration, prompt, retry, reveal, choice, hunt, and continuation decisions.
The old app-side turn-plan callback chain, attempt dictionaries, and separate policy
timers were removed. Completion tokens reject stale callbacks across replay/navigation.

`bash scripts/check-track1.sh` passed: 65 engine tests, 108 app tests, enabled-content
checks (3 packs / 51 pages), 51 matching enabled-page alignments, and the 63-bucket
minimum-three-variants template audit. The iOS build reported no Swift source warnings
or errors. A repeat run found a prompt/pause race, now fixed; hunt pages are separate
test cases to avoid bundling seven timed scenes under one XCTest timeout. No assertions
were removed, time limits inflated, or tests disabled.

The final unsigned Release build also passed after the cancellation/replay guards.
All results are local. GitHub execution remains deferred by owner instruction; physical
microphone/accessibility acceptance and the existing 44 missing Sarah recordings remain
separate Track 2/account/content work. No additional artwork was installed or requested.

## November 23, 2026 — Track 2 local work

See [the numbered Track 2 report](TRACK2_STATUS.md). Large-text captions and dialogs
scroll, full library titles wrap, Ask Inkydu has dark text and semantic disabled
state, playback targets meet 44pt, landscape phone controls clear the notch, and
VoiceOver receives stable sentence labels and isolated modal content. The hunt
fallback mascot is a real button; active hunts reserve clear illustration space above
the controls, and AX page arrows stay above the caption. Existing artwork and Reduce Motion behavior remain.

All 111 app tests pass. An unsigned arm64 iOS Release build (iOS 17 target) succeeds.
`check-track2.sh` passes on that actual device bundle: all 51 enabled pages have
matching alignments, 51 illustrations meet the new size budgets, and all five app/SDK
privacy manifests are packaged with no structural issues. No device was installed.
Native phone/13-inch iPad screenshot candidates and AX5 review captures are prepared;
see `screenshots/README.md`. No screenshots or app were uploaded.

The owner confirmed baseline devices and account/privacy setup are not ready.
Physical audio/memory/VoiceOver acceptance, the 44 Sarah recordings, current provider
retention evidence, owner privacy/support URLs and rights review, signed archive
validation, and Store submission remain explicit outstanding inputs.

## November 30, 2026 — selective ZIP integration

The ZIP's static blurred story backdrop is integrated into the current Track 2
screen. A cached 96-pixel-wide copy of the page supplies the backdrop; the foreground
spread stays aspect-fit, with the separate hunt control footer and large-text/modal
accessibility behavior retained. Background art neither receives taps nor appears
in VoiceOver. No new illustrations, recordings, dependencies, or spoken lines were added.

The ZIP's stale architecture comments were corrected and its audio review/checklist
clarifications adopted. Audio-session ownership and executable audio code did not
change. Physical baseline memory/audio/accessibility acceptance and the account,
privacy, and recording inputs above remain outstanding.

Verification of the integrated build: all **111 app tests pass**
(`/private/tmp/Inkydu-Backdrop-20261130.xcresult`), and the unsigned arm64 iOS
Release build succeeds. Phone and full-screen 13-inch iPad captures were refreshed,
including AX5 read-along/hunt layouts. No physical-device performance claim is made.
