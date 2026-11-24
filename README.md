# Inkydu

An AI storytime companion for ages 3-5, built for Head Start classrooms.

Start with `CLAUDE.md` for the product/safety architecture this app must respect, then
`CAPSTONE_ROADMAP.md` for what's left to build and how it's split.

The current implementation and remaining release requirements are documented in
[release readiness](docs/RELEASE_READINESS.md). All books now use
[story packs](docs/STORY_PACK_FORMAT.md). Three books are enabled; four await artwork.
Speech responses come from approved templates; online speech input uses ElevenLabs.

Release builds use private-agent connections. An adult enrolls the installation from
**My Library → Classroom connection** using a single-use administrator code; see
[backend setup](backend/README.md). Unenrolled debug builds retain the public demo.
The existing blue penguin is Inkydu, the helper/guide throughout the app. Tap him
for local spoken help on launch, library, classroom setup, and ending screens; use
Ask Inkydu for story questions. Bunnyfield retains seven verified Oinky hunts.
Additional story artwork and pig insertions are deferred by owner preference.

```sh
swift test --package-path InkyduEngine
bash scripts/test-ios.sh
python3 scripts/audit-content.py
```

The iOS suite uses simulated narration and microphone hardware; physical-device
acceptance remains required for audio changes. Backend setup/tests are in
[backend/README.md](backend/README.md).

Run all local Track 1 checks with `bash scripts/check-track1.sh`. The
[numbered completion report](docs/TRACK1_COMPLETION.md) maps implementation and
verification to the original worksheet. No GitHub push is required.

Track 2's local content/polish work and remaining account/device acceptance are mapped
by worksheet number in [Track 2 status](docs/TRACK2_STATUS.md). Run its read-only
resource checks with `bash scripts/check-track2.sh /path/to/Inkydu.app`.
Native phone/iPad screenshots and capture instructions are in
[screenshots](docs/screenshots/README.md).
