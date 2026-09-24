/// Public facade for `InkyduEngine`. P1 scope only — no `advance()`/`currentAnimationCue()`
/// yet (those are P2/P3, once `SceneFSM` exists). The app only ever sees `ClassificationResult`
/// and opaque `ApprovedLine` values from this type; it never constructs a child-facing
/// string itself.
public struct InkyduEngine: Sendable {
    public init() {}

    public func classify(transcript: String, answerContext: AnswerContext = AnswerContext()) -> ClassificationResult {
        Classifier.classify(transcript: transcript, answerContext: answerContext)
    }

    public func selectResponse(for context: TurnContext, rng: inout some RandomNumberGenerator) -> ApprovedLine {
        let key = MoveSelector.templateKey(for: context)
        let candidate = TemplateLibrary.standard.select(for: key, rng: &rng)
        guard let verified = OutputVerifier.verify(candidate, in: .standard) else {
            preconditionFailure("selectResponse produced a candidate that failed verification — this should be unreachable, since the candidate was drawn from the same library the verifier checks against")
        }
        return verified
    }

    /// Direct template access for call sites that aren't triggered by classifying child
    /// speech at all (mic-muted prompt, narration-finished prompt, story-finished, etc.) —
    /// these are UI/session events, not classification outcomes, so forcing them through
    /// `classify`/`selectResponse` with invented `Intent`/`Confidence`/`Safety` values would
    /// be dishonest. Still goes through the same `TemplateLibrary.select -> OutputVerifier.verify`
    /// gate and returns only an opaque `ApprovedLine`.
    public func line(for key: TemplateKey, rng: inout some RandomNumberGenerator) -> ApprovedLine {
        let candidate = TemplateLibrary.standard.select(for: key, rng: &rng)
        guard let verified = OutputVerifier.verify(candidate, in: .standard) else {
            preconditionFailure("line(for:) produced a candidate that failed verification — this should be unreachable, since the candidate was drawn from the same library the verifier checks against")
        }
        return verified
    }
}

public extension InkyduEngine {
    func selectResponse(for context: TurnContext) -> ApprovedLine {
        var rng = SystemRandomNumberGenerator()
        return selectResponse(for: context, rng: &rng)
    }

    func line(for key: TemplateKey) -> ApprovedLine {
        var rng = SystemRandomNumberGenerator()
        return line(for: key, rng: &rng)
    }
}
