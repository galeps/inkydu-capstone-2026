/// Independent of `Confidence`. `s2Escalate` bypasses normal move selection entirely and
/// routes to `TeacherMoveID.safetyBoundary`, regardless of intent or confidence.
public enum Safety: String, CaseIterable, Codable, Hashable, Sendable {
    case s0Normal
    case s1Caution
    case s2Escalate
}
