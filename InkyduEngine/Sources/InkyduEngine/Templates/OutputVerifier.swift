/// The actual enforcement point for invariant 1. In P1 this is tautologically true — the
/// only way to obtain an `ApprovedLine` at all is by drawing it from `library` itself
/// (construction lockdown, see `ApprovedLine`) — but it's the gate every future
/// candidate-producing code path must clear before a line reaches TTS, including any
/// future generation experiment. Verification is by `TemplateLineID` membership, never by
/// comparing string contents.
public enum OutputVerifier {
    public static func verify(_ candidate: ApprovedLine, in library: TemplateLibrary = .standard) -> ApprovedLine? {
        library.contains(candidate.id) ? candidate : nil
    }
}
