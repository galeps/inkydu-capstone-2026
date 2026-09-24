enum FeatureFlags {
    /// The passive RMS-based ambient speech monitor (`MicManager.startSpeechMonitor`)
    /// used to arm constantly during narration and auto-trigger listening on any
    /// loud-enough sound, with no real speech/non-speech discrimination and no echo
    /// cancellation. Confirmed (see docs/ELEVENLABS_INTEGRATION_AUDIT.md §3) as the
    /// actual, present-day cause of "narration randomly pauses" and spurious "I didn't
    /// hear you" — disabled by default and now fully removed from
    /// StoryExperienceViewModel, not just gated off. The production listening path is
    /// explicit only: a scheduled comprehension question, or the child tapping
    /// "Ask Inkydu."
    ///
    /// Kept here (unused) as a marker of why this flag defaults false and should not be
    /// resurrected without real acoustic echo cancellation — a prior attempt at that,
    /// using AVAudioEngine voice processing, caused audio distortion instead (see commit
    /// 9483935). Re-enabling hands-free barge-in should be its own project that also
    /// rebuilds the arming logic, not a flip of this flag.
    static let experimentalHandsFreeBargeIn = false
}
