# Track 2 status — November 23, 2026

The owner requested finishing everything possible locally while baseline hardware,
Apple account setup, and current provider privacy evidence are unavailable. The
numbering below matches **Track 2 — Content, Polish & Store Readiness** on the
worksheet. Local completion does not mark the entire track or Store submission complete.

| Worksheet number | Local work delivered | Remaining external acceptance |
|---|---|---|
| **1. Mascot art** | Existing owner-selected blue penguin/mouth/launch/icon retained, neutral filenames, and explicit art direction in `ASSET_REQUIREMENTS.md`. No generated replacement or new Oinky art. | Owner review of artwork/content rights before publication. No redesign is requested. |
| **2. Read-along for every story** | All 51 pages in the three enabled stories have real alignment data matching narration. Accessible captions expose the current sentence; long text scrolls and resets on a new sentence. | Four hidden unfinished books remain deferred by owner. No fake timings were added. |
| **3. Compression** | Existing 72% reduction retained. New audit enforces 2048px / 768 KiB per spread, average ≤450 KiB, and opaque 1024px icon. Conversion pipeline preserves transparent assets and skips existing JPEGs. | Confirm visual quality and resident memory on baseline hardware; compressed bytes are not a memory measurement. |
| **4. App Store readiness** | Actual phone/13-inch iPad screenshot candidates, reproducible no-audio capture tool, listing/reviewer notes, privacy data-flow inventory, and an audit of five manifests in the unsigned iOS Release bundle. | Apple signing/account, current provider retention/privacy review, owner privacy/support URLs, rights/age/category/privacy answers, final signed archive privacy report, image approval and upload. No account or submission was changed. |
| **5. Baseline hardware** | iOS 17 target and unsigned arm64 device Release build verified locally. Baseline acceptance record added to `FINAL_PHYSICAL_DEVICE_ACCEPTANCE.md`. | Physical iPhone 11 and iPad 7th generation audio/route/interruption/offline/memory sessions. A newer paired phone and simulators do not satisfy this item. |
| **6. Accessibility** | Large-text wrapping for Ask Inkydu and book titles, bounded scrolling captions/dialogs/choices/end screen, notch clearance, ≥44pt playback touch targets, dark Ask text for contrast, semantic disabled state, modal focus isolation, named classroom fields, stable sentence VoiceOver labels, and a real continue button for hunt fallback. Active hunts reserve a footer for controls so the whole authored target stays clear; AX captions keep page arrows above the text. Existing Reduce Motion guards retained. | Human VoiceOver order/actions, scrolling and control reachability, both landscape directions, and Reduce Motion acceptance on physical phone/iPad. Simulator captures are layout evidence only. |

## Verification

- **111 app tests passed** on iPhone 17 Pro Max / iOS 26.3, including AX5 Ask button sizing, sentence transitions/gaps, all seven hunts and the existing audio/scene regressions. Test bundle: `/private/tmp/Inkydu-Track2-verified-20261123.xcresult`.
- **Unsigned arm64 iOS Release build passed**, deployment target iOS 17. No signing, device install, TestFlight upload, or Store submission was performed.
- Resource check passed: **3 enabled packs / 51 pages**, **51 matching alignments**, **51 illustrations / 20,287 KiB**, **five packaged privacy manifests / zero structural issues**.
- The existing 44 missing Sarah recordings remain listed in `Inkydu/NarrationAudio/pending.json`; on-device TTS keeps those approved lines available. No provider key was configured and no paid rendering was attempted.
- Swift source compilation reported no warnings/errors. Apple's App Intents metadata tool reports its existing notice that no AppIntents dependency is present.

## Reproduce

```sh
bash scripts/test-ios.sh
bash scripts/check-track2.sh /path/to/Inkydu.app
python3 scripts/capture-screenshots.py --app /path/to/Debug-iphonesimulator/Inkydu.app
```

See `screenshots/README.md` for capture dimensions and simulator setup, and
`APP_PRIVACY_REVIEW.md` for the technical disclosure inventory and Apple references.
The resource checker is deliberately scoped to enabled content and structural checks.
It does not certify provider retention, legal compliance, Store approval, or physical
accessibility. Strict recording checks must still report the 44 missing recordings.
