# Approved template variant audit — November 14, 2026

63 populated template buckets, 199 line identities. Every populated bucket now has at least three variants.

| Move | Buckets | Minimum variants | Maximum variants |
|---|---:|---:|---:|
| AF | 6 | 3 | 4 |
| CL | 13 | 3 | 4 |
| CM | 6 | 3 | 3 |
| PM | 3 | 3 | 3 |
| RD | 25 | 3 | 4 |
| RM | 6 | 3 | 3 |
| SB | 1 | 5 | 5 |
| SE | 2 | 3 | 3 |
| VM | 1 | 3 | 3 |

The thin vocabulary and prediction buckets received approved variants. The four
single-variant topic praise buckets reuse existing approved praise recordings for their
additional variants. Hunt phrasing has its own approved buckets. Forty-four unique
lines still need Sarah recordings; the exact pending inventory is in
`Inkydu/NarrationAudio/pending.json`. Local speech synthesis keeps those lines usable.

Reproduce with:

```sh
swift run --package-path InkyduEngine ExportTemplateManifest --audit
swift test --package-path InkyduEngine
```

The count check is enforced by `TemplateLibraryCoverageTests`. This audit measures
phrasing breadth, not policy review or recording completeness. Seven scene-specific comment buckets now cover the Bunnyfield pages without a quiz.
Five pages lack a pig; their hunts remain disabled. The owner has deferred new pig
artwork, so these are outside the current scope.

Three navigation-guide buckets add nine approved help lines for launch, classroom
setup, and ending screens. Library help reuses existing recorded library prompts.
