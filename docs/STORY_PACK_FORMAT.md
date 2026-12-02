# Story packs (schema 1)

Each book lives in `Inkydu/StoryPacks/<book-id>/`. The Xcode folder resource copies
this directory recursively, and the library discovers manifests at launch. All seven
existing books use this format. The three complete books remain enabled.

`manifest.json`:

```json
{
  "schemaVersion": 1,
  "id": "my-book",
  "title": "My Book",
  "contentFile": "content.json",
  "coverImageName": "StoryPacks/my-book/cover.jpg",
  "isAvailable": false,
  "sortOrder": 8,
  "speechReplacements": {},
  "huntTargets": {}
}
```

`content.json` contains `characters`, `vocabulary`, and `pages`. Each page has a unique
`page_id`, fixed authored `narration`, `imageName`, and optional `interaction` or
`comment`. A page cannot have both a quiz and a comment. Comments use the fixed
`StoryComment` identifiers (for example `"comment": "bunnyfieldCalm"`) and resolve
through the approved template library; arbitrary strings are rejected. Existing
content files are complete examples. Interaction fields are `prompt`, `expectedAnswer`,
`answerAliases`, `choices`, `hint`, `answerReveal`, `allowFreeResponse`, and `autoListen`.

Images can use asset-catalog names or bundle-relative paths, as above. A book appears
only if its manifest enables it and its cover and all page images exist. Malformed,
empty, duplicate-page, unsupported-version, and unsafe-content-path packs are rejected.
Loading a missing book clears the previous book, so stale content cannot replay.

Pronunciation substitutions belong in `speechReplacements`, keyed by exact source text.
They apply to local speech synthesis. Recordings and alignment use the original text.

Add a verified hunt target keyed by page ID, for example:

```json
"huntTargets": {
  "9": {"x": 0.73, "y": 0.64, "radius": 0.10}
}
```

Coordinates are fractions of the **entire illustration**, with origin at its top-left.
The aspect-fit renderer maps taps and highlights into that coordinate system. Never
invent targets for pages where the character has not been located. Bunnyfield pages 4–9 and 12
have verified targets; see `BUNNYFIELD_INTERACTIONS.md` for the illustration audit. A comment completes before its hunt begins. The hunt
accepts a spoken discovery or a picture tap, gives one highlight hint, then offers the
mascot fallback and automatically continues if the child does nothing. Offline turns
use the same picture/tap/timeout ladder without opening a microphone.

Fixed story text is authored content, not generated AI output. All interactive teacher
phrasing must be added to the engine's approved template library. Safety evaluation
precedes normal answer/hunt handling.

Recordings use the first 20 hex characters of SHA-256 of trimmed source text, stored
under `Inkydu/NarrationAudio/<hash>.mp3`. Timings use
`Inkydu/NarrationTimings/<book-id>_page<page-id>.json`. Associated `.source.json` files
fingerprint narration text and audio so changed sources can be realigned.

```sh
python3 scripts/audit-content.py
python3 scripts/render-narration.py --check
python3 scripts/generate_narration_alignments.py --check
```

The last two checks intentionally fail while recordings/alignments are missing. With
an ElevenLabs production key provided in the environment, omit `--check` to produce
the assets. These production tools upload fixed authored text and bundled recordings;
they do not use children's speech. Do not substitute estimated timing data.

Pack validation also rejects unsafe cover/page image paths, whitespace-only prompts
or closed answers, normalized duplicate/empty choices, and invalid inline hunts
even when a manifest supplies an override. An unseen content-only pack is covered
by engine tests; loading a new book does not require a book-specific Swift branch.
