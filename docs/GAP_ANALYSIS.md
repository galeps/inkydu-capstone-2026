> Historical design/snapshot: see [current release readiness](RELEASE_READINESS.md) and
> [story-pack format](STORY_PACK_FORMAT.md). Live agent answers described below have
> been replaced by locally selected approved templates; remote audio output is disabled.

# Gap Analysis

Every contradiction found between the code, `docs/PHASE0_BRIEF.md`, and the other
`docs/` specs, ranked by severity. `file:line` cites the current repo state. Where docs
disagree with each other, both sides are cited and a resolution is recommended — none of
these have been silently picked; anything that's a product/legal call rather than an
engineering one is labeled as the owner's to make.

`docs/PHASE0_BRIEF.md`'s six invariants are treated as authoritative over the older docx
specs wherever they conflict, since they're the owner's most recent, explicit statement of
intent. Contradictions *between* the older docs are still surfaced below even where the
brief already settles the engineering answer, because the source docs themselves need
reconciling (they're distributed to teachers/content-writers and referenced individually).

## Critical

**1. The AI writes freeform speech and speaks it directly to the child — the single
biggest invariant-1 violation.**
`AITeacherService.swift:57-147` builds a prompt (raw child utterance interpolated at
line 129) and calls an on-device `LanguageModelSession` (`AITeacherService.swift:66,145`)
which composes a JSON object including a free-text `spokenReply` field
(`AITeacherService.swift:86`). Safety is enforced only via prose instructions to the model
(`AITeacherService.swift:67-96`, e.g. "never be scary, harsh, or shaming") — there is no
code-level filter. The result is spoken to the child verbatim:
`StoryExperienceViewModel.swift:422` (`bubbleText = personalizedReply(from: plan)`) →
`StoryExperienceViewModel.swift:430` (`narrationManager.speak(bubbleText, ...)`). This
directly violates invariant 1 ("no freeform generated language ever reaches the child")
and the patent's output-verification claim. **Fix path:** `docs/ARCHITECTURE.md` §
`OutputVerifier` / `docs/ROADMAP.md` P1.

**2. No confidence (C0–C3) or safety (S0–S2) layer exists anywhere in the codebase.**
`InkyduTurnPlan.isCorrect` is a bare `Bool` (`InkyduAIModels.swift:24-34`) — not a scale.
The nearest thing to a confidence signal is `tokenOverlapScore`
(`AITeacherService.swift:524-534`) compared against hardcoded thresholds of `0.6`
(`AITeacherService.swift:423`) and `0.7` (`AITeacherService.swift:402`) — an ad hoc
fuzzy-match heuristic, not a defined scale, and there is no safety-state concept at all.
This is the core of the patent; the product does not currently embody its own IP.
**Fix path:** `docs/ARCHITECTURE.md` § `ConfidenceEvaluator`/`SafetyEvaluator`.

**3. The spec docs disagree on the core architecture: template-selection vs. constrained
generation.**
`docs/Inkydu_Overview.md` ("No AI-generated responses. Only prewritten teacher lines from
FSM") and `docs/Safety-Processing-Teacher_Moves.md` ("The child-facing AI never generates
free-form language... all responses are selected from an approved Teacher-Move Template
Library") both mandate template-selection-only. `docs/Provisional_Patent.md` instead
claims the invention is *constrained but generative* AI output checked by a verifier — its
worked examples show the model composing novel sentences (e.g. "Yes, he does look sad.
Sometimes we feel sad when we feel different from others...") which are then checked, not
selected from a canned list. `docs/PHASE0_BRIEF.md` invariant 1 sides explicitly with
template-selection-only, but also invokes "the patent's output verification claim,"
which only fully makes sense under the patent's generate-then-verify model. **This is a
legal-document question, not an engineering one: the patent's claim language needs to be
reconciled with the as-built, template-only product before or alongside a patent filing
update. Owner's call.**

**4. The engineering safety doc conflates confidence and safety into one scale; the
patent keeps them independent.**
`docs/Safety-Processing-Teacher_Moves.md`'s confidence table defines `C0 — Unsafe /
Flagged content / Safety redirect` — i.e., C0 *is* the safety mechanism. `docs/
Provisional_Patent.md` is explicit that "confidence level does not indicate whether
content is safe or unsafe" and defines a fully separate `S0 Safe / S1 Ambiguous / S2
Restricted` scale. `docs/PHASE0_BRIEF.md` invariant 2 adopts the patent's independent-scales
model. **Recommendation: correct `Safety-Processing-Teacher_Moves.md`'s confidence table
to remove the C0/"Unsafe" row and add the S0–S2 scale as a separate table** — this is a
content fix inside an existing doc, not a design decision, so it's flagged here rather than
left to the owner, but the actual doc edit is out of scope for this documents-only session.

**5. Deployment target and FoundationModels requirement are incompatible with both the
stated hardware baseline and the owner's own test device.**
`IPHONEOS_DEPLOYMENT_TARGET = 26.2` (`Inkydu.xcodeproj/project.pbxproj:226` Debug,
`:283` Release). `FoundationModels` (used at `AITeacherService.swift:3-4,29-30,57-58`)
requires iPhone 15 Pro or newer for on-device model access. This is incompatible with:
the Head Start baseline stated in `docs/PHASE0_BRIEF.md` invariant 6 and
`docs/Inkydu_Overview.md` (iPhone 11 / iPad 7th gen), and the owner's actual test device
(iPhone 12/13, which the brief notes "cannot run Apple Intelligence"). **Fix path:**
`docs/ROADMAP.md` P0 (deployment target → iOS 17, remove FoundationModels).

## High

**6. Child's live speech transcript is rendered as on-screen text.**
`TranscriptBadge` (`ContentView.swift:537-589`) displays `cleanedTranscript` from the
live transcript whenever non-empty (`ContentView.swift:376-382`, gated by
`shouldShowTranscript`, `ContentView.swift:438-441`), sourced from
`MicManager.transcript` (`MicManager.swift:14`) via `StoryExperienceViewModel.swift:219-224`.
Direct violation of invariant 4 (no text ever shown to the child). `StoryStatusBadge`
(`ContentView.swift:478-535`, used at `:369-374`), `ArrowButton`
(`ContentView.swift:591-608`, used at `:322-345`), and `HomeButton`
(`ContentView.swift:610-622`, used at `:308`) are UI chrome that also conflicts with
invariant 4's explicit "no next/home buttons" — see `docs/ROADMAP.md` P3 for scope
(whether *any* tappable navigation chrome survives is the owner's call; the invariant as
written says no).

**7. The child's name is extracted from live speech by two independent code paths.**
LLM path: the model is instructed to extract the name into `extractedChildName`
(`AITeacherService.swift:94,139`, `"- If the child says their name, extract it."`).
Rule-based fallback: `extractChildName` (`AITeacherService.swift:466-490`) pattern-matches
`"my name is"` / `"i am"` / `"i'm"` and takes the next token — naively enough that "I am
ready" extracts "Ready" as a name. The extracted name is persisted in memory
(`StorySessionProfile`, `InkyduAIModels.swift:71-105`, write at `:78-81`) and spoken back
to the child (`personalizedReply`, `StoryExperienceViewModel.swift:581-593`, line 592
prepends `"\(knownName), "` to the reply). Verified: no `UserDefaults`/`FileManager`
writes anywhere in the codebase, so this does not violate invariant 3's "nothing on disk"
rule — but it contradicts the safety-spec's general intent to minimize PII handling, and
name extraction isn't needed for template-based response selection at all. **Fix path:**
delete both extraction paths in `docs/ROADMAP.md` P1 (they don't survive the
`AITeacherService` → engine-classifier rewrite).

**8. `story.json` has no scene/interaction-beat structure, and the Oinky Hunt mechanic
does not exist.**
Current `story.json` (114 lines) is a flat 12-page array where 5 pages carry a single
`interaction` object each (4 closed Q&A, 1 open free-response) — see structure detail in
`docs/ARCHITECTURE.md`. `docs/Inkydu_Overview.md`'s FSM schema (scenes BF01–BF12) instead
specifies **two** interaction beats per scene: a comment/observation beat, then a
recurring "find Oinky the hidden pig" beat with a one-hint ladder before auto-continuing.
None of that exists in code. Compounding this, `StoryModels.swift:69-127`
(`StoryInteractionFactory.resolvedInteraction`) hardcodes a **duplicate** copy of the same
5 interactions, by `page_id` switch-case, as a fallback for when `page.interaction` is
`nil` from JSON — i.e. interaction content already has two sources of truth that must be
kept in sync by hand. **Fix path:** `docs/ROADMAP.md` P2, delete the Swift-side duplicate
entirely, all content lives in story data.

**9. Bundle ID and dev team belong to a departed intern; Release config is missing the
team entirely.**
`PRODUCT_BUNDLE_IDENTIFIER = edu.former-intern.Inkydu` (`project.pbxproj:317` Debug,
`:353` Release). `DEVELOPMENT_TEAM = TEAMID_REDACTED` appears **only** in the Debug config
(`project.pbxproj:301`) — the Release config block (`project.pbxproj:330-364`) has no
`DEVELOPMENT_TEAM` key at all, which would break Release/TestFlight archiving as-is, not
just raise an ownership concern. **Fix path:** `docs/ROADMAP.md` P0.

**10. `LICENSE` is MIT for a patented commercial product.**
Root `LICENSE` (1,072 bytes) is standard MIT boilerplate, `Copyright (c) 2026
Inkydu-Capstone`. MIT grants broad sublicensing/redistribution rights that are in direct
tension with maintaining a pending provisional patent and a proprietary commercial
product. **Fix path:** `docs/ROADMAP.md` P0 — replace with a proprietary/all-rights-reserved
license. Exact license text/terms is the owner's call (may involve counsel given the
pending patent).

## Medium

**11. No test target exists anywhere in the repo.**
No `Package.swift`, no `*Tests` directory, no `XCTest`/`Testing` import anywhere
(confirmed via repo-wide search). Zero automated coverage for intent classification, name
extraction, answer matching, or the implicit story-playback state machine. **Fix path:**
`docs/ROADMAP.md` P1 introduces the first tests, alongside `InkyduEngine`.

**12. `docs/Inkydu_Overview.md` contradicts itself on whether STT exists at all.**
Part 1 has a section titled "We Do NOT Transcribe Child Speech," arguing the system
should be audio-feature-to-intent only. Part 2 of the same document then defines
"Component 1 — Speech-to-Text (STT): Convert child speech into text for system use only"
as a required pipeline stage and suggests "iOS Speech Framework" or "OpenAI Whisper API."
`docs/Provisional_Patent.md` allows "optional... partial speech-to-text... for logging,"
and `docs/PHASE0_BRIEF.md` invariant 3 assumes STT text is produced and briefly held in
memory. **The actual code already resolves this in practice** — `MicManager.swift` does
run STT via `SFSpeechRecognizer` — but the doc itself should be corrected to stop
contradicting its own Part 1/Part 2. Doc-content fix, not an engineering decision.

**13. Patent claims word-independent classification; both the docs' proposed approach
and the actual fallback code are word-based.**
`docs/Provisional_Patent.md`'s novelty claim is explicit: "Independence from Specific
Words or Phrases... does not rely on recognizing specific words or phrases." But
`docs/Inkydu_Overview.md`'s proposed Intent Classifier component suggests "Rule-based
keyword matcher (fastest for MVP)" or an LLM prompt over STT text — both word/text-based.
The actual fallback code matches this word-based reality:
`isQuestionIntent` (`AITeacherService.swift:449-455`) is literally `hasPrefix` checks on
"why/what/how/who/where". This is consistent code-and-doc-proposal behavior, but it
contradicts what the patent claims as the invention's distinguishing mechanism. **Owner's
call whether the patent claim needs updating to match the as-built (word/text-based)
approach, or whether a future acoustic-feature classifier is actually still planned.**

**14. Three incompatible teacher-move taxonomies across three docs.**
`docs/Inkydu_Safety_Reference_for_head_Start.md` defines 22 granular moves across three
categories. `docs/Safety-Processing-Teacher_Moves.md` defines a 9-ID scheme: RM, CM, VM,
PM, AF, CL, RD, SB, SE. `docs/Provisional_Patent.md` defines ~7 categories with
*different full-name definitions for the same abbreviations* — e.g. `RM` = "Reading
Move"/"Read, narrate" in the safety doc vs. "Reinforce Meaning" in the patent. None of the
three agree on names, counts, or definitions. **Recommendation:** use the 9-ID scheme
from `docs/Safety-Processing-Teacher_Moves.md` as the canonical engineering base (see
`docs/ARCHITECTURE.md` § `TeacherMoveID`) since it's the most implementation-ready; fully
reconciling the 22-item content list and the patent's category definitions against it is
the owner's call (the patent's definitions in particular may need legal sign-off before
changing).

**15. Page image assets are large and hardcoded 1:1 to the single story.**
Twelve PNGs at 1.37–1.93 MB each (`Assets.xcassets/page1.png`…`page12.png`), ~20 MB total
(`du -ch` confirms). Referenced directly by `story.json`'s `imageName` fields with no
compression pass. Will not scale to the 4–5 additional stories planned in
`docs/ROADMAP.md` P4. **Fix path:** `docs/ROADMAP.md` P5.

**16. `docs/Inkydu_Overview.md` self-contradicts on mascot placement and introduces an
undocumented 4th UI element.**
Its "Screen Layout" section states "Persistent element: Small Inkydu penguin in **bottom**
corner," while its later "UI Design Principle (MVP)" section states "**Top** corner: small
Inkydu mascot" — both presented as normative in the same document. Separately, its UI
section also describes "a small speech bubble appears near him [when Inkydu speaks]" and
"a soft glow appears around the mic indicator [when the child speaks]" — introducing
on-screen content and a fourth animation state beyond the exactly-three animations invariant
4 (and this same document, elsewhere) specifies. **Doc-content fix + a product decision:**
which corner, and whether the speech bubble/mic glow survive as one of the three allowed
animation slots or get cut entirely. Owner's call.

## Minor

**17. Age range mismatch.** `docs/PHASE0_BRIEF.md` and `docs/Inkydu_Overview.md` both say
ages 3–5. `docs/Provisional_Patent.md`'s Definitions section says "approximately ages
3–7." Likely just needs the patent's definition tightened to match the product's actual
target, but that's a legal-document edit — owner's call.

**18. Undocumented parent-permission exception for audio storage.**
`docs/Inkydu_Safety_Reference_for_head_Start.md`'s forbidden-behaviors checklist phrases
one item as "Store raw voice/audio by default (**unless explicit parent permission**),"
implying a permissioned-storage path exists. No other doc, and no code, designs for this
exception — invariant 3 states an absolute no-persistence rule with no carve-out.
**Owner's call:** either this phrase is stale and should be deleted from the safety-ref
doc, or a genuine consent-gated storage feature is wanted for some future purpose (e.g.
parent-facing progress reports) and needs its own design.

**19. Mascot reference asset doesn't meet the spec's own requirements.**
`docs/Inkydu_Overview.md` requires the penguin asset be "Transparent background, Square
format, at least 2000px, PNG or SVG." The actual `docs/inkydu_character_reference.jpg` is
a JPEG (798×838px, no alpha channel) — under the resolution minimum and the wrong format
entirely. Likely just a placeholder reference rather than a production asset, but worth a
one-line confirmation from the owner before it's treated as final art.

**20. Framing mismatch: single-story MVP vs. multi-story roadmap.**
`docs/Inkydu_Overview.md`'s "What Not To Build" list states "One story. One loop.
Perfectly" as an MVP-scope invariant. `docs/PHASE0_BRIEF.md` P4 plans a story-pack
architecture for "4–5 more stories." Not a real conflict — P4 is explicitly a later phase
— but the Overview doc frames single-story as a permanent constraint rather than a
phase-gated milestone, which could confuse a future reader of that doc in isolation. Worth
a one-line note added to that doc's own framing; no engineering impact.
