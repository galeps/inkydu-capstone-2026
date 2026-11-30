# App UI captures

## Background integration — November 30, 2026

Story captures now include the ZIP's blurred page backdrop, integrated with our
Track 2 controls and clear hunt footer. Library captures retain their earlier UI;
the manifests record which capture batch each image came from. Accessibility
exports continue to show the largest text size. These remain local review materials.

## Track 2 export — November 23, 2026

`store/` contains native-resolution captures from the actual Debug app on iPhone
17 Pro Max and iPad Pro 13-inch (M5), not mockups. Each device set shows library,
Goldilocks read-along/Ask Inkydu, Bunnyfield, Mountain Music, and the authored
find-Oinky highlight. Portrait library screens remain portrait; story screens are
exported landscape by rotating the simulator's backing raster when necessary.
No artwork, text, or controls are composited; nothing is resized or cropped.

Phone exports are 1320×2868 (library) / 2868×1320 (story). iPad exports are
2064×2752 / 2752×2064. These match the current
[Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications).
`manifest.json` records simulator IDs, book/page, build version, capture time, and
whether the source was uncommitted. Review image/content rights and compare against
the final Release build before uploading. These files have not been uploaded.
An app preview video is optional and is not supplied by this export.

`accessibility/` contains AX5 layout review captures, not Store screenshot candidates.
They do not certify physical-device VoiceOver/Reduce Motion acceptance.

Reproduce from a built Debug app (the script rejects a Release bundle):

```sh
python3 scripts/capture-screenshots.py --app /path/to/Debug-iphonesimulator/Inkydu.app
python3 scripts/capture-screenshots.py --app /path/to/Debug-iphonesimulator/Inkydu.app \
  --accessibility --output docs/screenshots/accessibility
```

The default simulators are those listed above. Override `--iphone` / `--ipad` for
another local ID with the same pixel dimensions. Text size is restored after capture.
On iPadOS 26, first select **Settings → Multitasking & Gestures → Full Screen Apps**
on the simulator. Windowed Apps captures include the Home Screen and are unsuitable
for this set. Review every export visually; dimensions alone cannot detect this.
This setup was selected through a temporary XCTest UI driver during this run;
no physical device settings were changed. Windowed iPadOS 26 operation is not
covered by these full-screen captures or the iPhone 11/iPad 7 baseline acceptance.
Preview hooks use the production views and authored story targets while suppressing
narration, microphone input, and network calls. No paid assets are generated.

## Earlier development captures

`goldilocks-iphone17.png` is captured from the actual final Debug app build on the
installed iPhone 17 / iOS 26.3 simulator. It shows the caption wrapping beside Ask
Inkydu without overlap. The simulator's raw backing raster is portrait-oriented while
the app renders landscape; final Store screenshot export/orientation and required
phone/iPad sizes still need preparation and review.

The Debug-only preview opens an enabled book/page without narration, microphone use,
or a network/API call. After installing a Debug build in a booted simulator:

```sh
SIMCTL_CHILD_INKYDU_PREVIEW_STORY=story2 SIMCTL_CHILD_INKYDU_PREVIEW_PAGE=2 \
  xcrun simctl launch --terminate-running-process booted com.inkydu.app
xcrun simctl io booted screenshot /tmp/inkydu-story-preview.png
```

These environment variables and the preview hook are absent from Release builds.

## Existing blue penguin guide — November 14, 2026

`library-guide-iphone.png`, `library-guide-ipad.png`, and `end-guide-iphone.png`
show the actual Debug app with the existing blue penguin, using the local preview
hook. No generated artwork was installed. Navigation guide previews use
`SIMCTL_CHILD_INKYDU_PREVIEW_STAGE=library` or `end`; these hooks are absent from
Release builds. These are layout review captures, not a claim of physical-device
accessibility acceptance or final App Store screenshot approval.
