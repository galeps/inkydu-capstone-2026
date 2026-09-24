/// Canonical 9-value teacher-move taxonomy (`docs/DECISIONS.md` #2, sourced from
/// `docs/Safety-Processing-Teacher_Moves.md`). The 22-item list in
/// `docs/Inkydu_Safety_Reference_for_head_Start.md` maps onto these IDs as content, not
/// as additional IDs.
public enum TeacherMoveID: String, CaseIterable, Codable, Hashable, Sendable {
    case readingMove = "RM"
    case comprehensionMove = "CM"
    case vocabularyMove = "VM"
    case predictionMove = "PM"
    case affirmationMove = "AF"
    case clarifyMove = "CL"
    case redirectMove = "RD"
    case safetyBoundary = "SB"
    case sessionEnd = "SE"
}
