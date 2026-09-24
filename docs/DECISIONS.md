# Owner Decisions (2026-07-24)

Resolves the six items raised at the end of Phase 0. These are binding; a future session
must not relitigate them without asking.

1. **Template-selection-only ships.** Invariant 1 stands as written: child-facing lines are
   selected from the approved library, never generated. To avoid sounding canned, the
   library must hold MANY variants per (TeacherMoveID, scene, beat) with randomized
   selection — naturalness comes from variant breadth, not from loosening the rule.
   The patent's constrained-generation claim will be reconciled separately by counsel;
   engineering does not wait on it and does not implement generation.
2. **Teacher-move taxonomy: the 9-ID set** (RM, CM, VM, PM, AF, CL, RD, SB, SE) is
   canonical. The 22-item list maps onto it as content, not as separate IDs.
3. **No parent-permission audio-storage exception.** Invariant 3 is absolute: no audio,
   transcripts, or names persisted, ever, under any consent flow. Remove the carve-out
   language from the safety reference doc.
4. **Mascot art is a placeholder.** `docs/inkydu_character_reference.jpg` AND the in-app
   assets (`inkyduMascot`, `inkyduMouthOpen`, `inkyduMouthClosed`, `AppIcon`) are all
   placeholders — note that the mouth frames are AI-generated files still named
   `ChatGPT Image Apr 21, 2026...`. Official vector arrives shortly. Write an
   `docs/ASSET_REQUIREMENTS.md` specifying what's needed (transparent PNG/SVG, square,
   ≥2000px, plus derived mouth-open/closed frames and an app icon) so the swap is
   mechanical.
5. **Phase order changes to P0a → P0b → P1 → P3 → P2 → P4 → P5.** Strip the UI before
   rebuilding the flow as an FSM, per your own sequencing note. Update ROADMAP.md.
6. **One navigation exception, explicitly named:** an INVISIBLE long-press on a fixed
   screen corner returns to the library. No visible affordance, no icon, no label. This is
   the teacher's session-exit and the developer's test path. Record it in CLAUDE.md as a
   named exception to invariant 4 so no future session adds a visible back button.

## P0 is split

- **P0a (do now, Linux-only):** bundle ID, DEVELOPMENT_TEAM in BOTH Debug and Release,
  proprietary LICENSE, deployment target 26.2 → 17.0, remove FoundationModels usage and
  its availability gates, add a shared Xcode scheme under
  `Inkydu.xcodeproj/xcshareddata/xcschemes/`.
- **P0b (blocked):** GitHub Actions macOS CI + TestFlight. Requires an Apple Developer
  Program account and an App Store Connect API key that I do not have yet. Do not start
  P0b; do not let it block P1.

## P0a specifics
- New bundle identifier: `com.inkydu.app`
- DEVELOPMENT_TEAM: leave as the literal placeholder `TEAMID_TBD` in both configs and
  flag it in the PR description — I'll fill in the real team ID when the developer account
  exists.
- LICENSE: proprietary / all-rights-reserved, copyright holder "[Project Owner]", year 2026.
  Keep it short; exact terms to be reviewed by counsel later.

## Care required on project.pbxproj
This file cannot be validated on Linux and a malformed edit makes the project unopenable
in Xcode. Edit it surgically — one key at a time, no reformatting, no reordering. After
editing, show me `git diff` for that file and confirm the diff touches ONLY the intended
lines.
