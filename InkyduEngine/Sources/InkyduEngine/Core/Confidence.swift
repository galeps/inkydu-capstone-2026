/// Independent of `Safety` — never derived from it, never derives it. See `docs/DECISIONS.md` #1
/// and `docs/GAP_ANALYSIS.md` Gap #4: confidence and safety must remain two separate scales.
public enum Confidence: String, CaseIterable, Codable, Hashable, Sendable {
    case c0Unclear
    case c1Weak
    case c2Adequate
    case c3Strong
}
