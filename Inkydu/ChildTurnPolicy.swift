import Foundation

/// Timing policy for a child's spoken turn, tuned for ages 3-5 rather than adult
/// conversational pacing. These are safety ceilings only — they exist so a listening
/// turn can never get permanently stuck (invariant 5), not to determine when the child
/// has "finished talking." End-of-speech detection is ElevenLabs' own turn-taking/VAD;
/// a transcript arriving is what actually ends a turn early. A ceiling firing with zero
/// transcript is the one legitimate "genuine silence" signal.
nonisolated struct ChildTurnPolicy: Equatable, Sendable {
    /// How long to wait, after the child has genuinely been invited to speak and the
    /// Agent has confirmed it's ready, before treating total silence as real "no
    /// speech" — not a per-word or thinking-pause timeout. A preschooler often pauses
    /// mid-thought; this must not read that as silence.
    let initialSpeechWaitSafetyCeiling: TimeInterval

    /// How long to wait for the Agent to connect and confirm readiness (SDK's
    /// onAgentReady callback / agentState reaching .listening) before falling back to a
    /// local friendly failure message.
    let agentReadySafetyCeiling: TimeInterval

    static let `default` = ChildTurnPolicy(
        initialSpeechWaitSafetyCeiling: 20.0,
        agentReadySafetyCeiling: 8.0
    )
}
