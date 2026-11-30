> Owner decision — November 14, 2026: retain the existing blue penguin as Inkydu,
> the mascot and app-wide helper/guide. No replacement artwork is requested.
> Any generated alternatives are unused drafts, not approved app assets.
> The specifications below are historical reference for a possible future asset swap.

## Current art direction and production budget — November 23, 2026

Track 2 item 1 is satisfied within the owner's selected scope: retain the existing
blue penguin, matching mouth frames, launch image, and opaque icon. The mouth/launch
filenames are neutral. Do not create a new mascot or add Oinky to unrelated artwork.
Maintain the whole-spread aspect-fit presentation and
bottom-trailing penguin. The old "official artwork expected" text below is historical,
not a replacement request or a release blocker. Artwork rights still need owner review.

November 30 update: the screen backdrop now uses a static, blurred and slightly
dimmed copy of the current spread; cream is the fallback when art is absent. This
adopts the ZIP feature without changing the selected illustrations or hunt layout.

Story spreads use opaque JPEG, maximum 2048 pixels on the longest edge, conversion
quality 0.88, maximum 768 KiB per file and average at most 450 KiB. The current 51
spreads total 20,287 KiB (about 72% smaller than the original PNGs). At 2048×2048,
a single RGBA decode is bounded at 16 MiB; actual app memory must still be measured
on baseline hardware. Do not infer resident memory from compressed file sizes.

For a new illustration, keep the original outside the asset catalog, run
`swift scripts/optimize-assets.swift` to preview, then `--apply` after inspecting the
output. The converter skips transparent art and never recompresses existing JPEGs.
Run `swift scripts/audit-assets.swift` (or `--json`) to enforce budgets and icon
dimensions/opacity. Compare the source/output at device size and zoomed text/detail
before accepting new assets. No further compression was applied to existing artwork.

## Historical future-swap reference

> November 13 update: filenames have been cleaned up; the images remain placeholder art.
> No official artwork was supplied or substituted in this update.

# Asset Requirements

All mascot/character art currently in the repo is a placeholder (`docs/DECISIONS.md` #4).
Official vector art is expected soon. This doc specifies what's needed so that swap is a
mechanical file replacement — same `.imageset` names, same file structure, no Swift or
`project.pbxproj` changes required.

## Current placeholder inventory

| Asset | Path | Current state |
|---|---|---|
| Reference image | `docs/inkydu_character_reference.jpg` | 798×838 JPEG, no alpha channel |
| Mascot | `Inkydu/Assets.xcassets/inkyduMascot.imageset/InkyduMascotNoBackground.png` | 1024×1024 PNG, RGBA (has transparency already) |
| Mouth open | `Inkydu/Assets.xcassets/inkyduMouthOpen.imageset/inkydu-mouth-open.png` | Placeholder art; neutral filename |
| Mouth closed | `Inkydu/Assets.xcassets/inkyduMouthClosed.imageset/inkydu-mouth-closed.png` | Placeholder art; neutral filename |
| Launch image | `Inkydu/Assets.xcassets/inkyduLaunch.imageset/inkydu-launch.png` | 692×1378 PNG |
| App icon | `Inkydu/Assets.xcassets/AppIcon.appiconset/InkyduMascot.jpg` | 1024×1024 baseline JPEG, no alpha |

None of these are final art. The mouth-frame filenames in particular are a visible tell —
replace them, don't just replace their contents, when official versions land.

## Requirements for official art

**Master mascot asset** (source of truth for everything else):
- Transparent background.
- Square format.
- At least 2000px on each side.
- PNG or SVG (SVG preferred if the final pipeline can rasterize it at multiple sizes).

**Derived assets** (same crop/scale/proportions as the master, so frame-swapping during
speech doesn't visibly shift the character):
- Mouth-open frame — transparent PNG, cropped/scaled to match the master.
- Mouth-closed frame — transparent PNG, cropped/scaled to match the master.
- Launch image — transparent or story-appropriate background per final launch-screen
  design.

**App icon — different rule than the rest:**
- 1024×1024, **opaque background, no alpha channel.** Apple's App Store icon validation
  rejects icons with transparency — this is the one derived asset that must *not* inherit
  the master's transparent background as-is; it needs its own opaque composite (e.g. the
  mascot on a solid or gradient backdrop).

## Goal

When official art arrives, it drops into the existing `.imageset` folders under their
existing names (`inkyduMascot`, `inkyduMouthOpen`, `inkyduMouthClosed`, `inkyduLaunch`,
`AppIcon`) — a file replacement, not a code change. `docs/ROADMAP.md` P4 is the suggested
checkpoint to do this swap if art hasn't arrived earlier.
