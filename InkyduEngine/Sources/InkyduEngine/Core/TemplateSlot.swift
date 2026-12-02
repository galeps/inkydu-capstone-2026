/// Every non-topic-specific content bucket ported from `Inkydu/TeacherResponses.swift`,
/// plus a handful of net-new slots for moves that have no existing content (`CM`/`VM`/`PM`/`SB`
/// — see `TemplateLibrary+CMVMPMContent.swift` and `TemplateLibrary+SBContent.swift`).
public enum TemplateSlot: String, CaseIterable, Codable, Hashable, Sendable {
    // RM
    case readyToRead
    case libraryPrompt
    case bookUnavailable
    case replayRequest
    case nextPage
    // SE
    case storyFinished
    // CL
    case listeningPrompt
    case handsFreePrompt
    case thinking
    case muted
    case speechUnclear
    // First-genuine-silence-only retry: gentle, no implication anything went wrong
    // (distinct from speechUnclear, which is used once something WAS heard but not
    // understood, or on a second silent attempt). See TeacherResponses.responsePatientRetry.
    case patientRetry
    // Connection/Agent failure — distinct from speechUnclear/patientRetry, which both
    // imply the child spoke and something didn't work out. This is used only when the
    // live conversation itself never became ready (network/Agent failure), so it must
    // never sound like "you were unclear."
    case connectionTrouble
    case incorrectAnswerPrefix
    // AF
    case genericPraise
    case comfort
    // RD
    case questionRedirect
    case revealAnswer
    case genericRedirect
    // CM / VM / PM — thin, non-topic, non-scene-grounded fallbacks. Scene-grounded lines
    // use the story-specific slots below (e.g. the bunnyfield* comment beats).
    case comprehensionGeneric
    case vocabularyGeneric
    case predictionGeneric
    // SB — placeholder pending real child-safety-policy review, see docs/ARCHITECTURE.md.
    case safetyRedirectGeneric
    // RD — S1 (caution) wiring: a gentle redirect, distinct from SB's explicit refusal
    // (reserved for S2) and from normal RD content (which isn't safety-motivated at all).
    case cautionRedirect
    case huntPrompt, huntHint, huntSuccess, huntContinue
    case bunnyfieldCover, bunnyfieldMissing, bunnyfieldCalm, bunnyfieldUpset
    case bunnyfieldPrediction, bunnyfieldSand, bunnyfieldResolution
    case launchGuide, connectionGuide, endGuide
}
