# Development UI capture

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
