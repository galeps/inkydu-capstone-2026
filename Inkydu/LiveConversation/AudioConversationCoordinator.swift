import AVFoundation
import Combine
import Foundation

enum AudioConversationMode: Equatable {
    case idle
    case localPlayback
    case transitioningToConversation
    case elevenLabsConversation
    case transitioningToPlayback
}

/// Single authoritative owner of the LOCAL_PLAYBACK vs ELEVENLABS_CONVERSATION
/// transition, AND (as of the definitive audio fix) the single deterministic owner
/// of every `AVAudioSession`/LiveKit audio-engine configuration change in the app.
/// Invariant this type exists to enforce: the two modes are never active at the
/// same time, and the session is never left in a half-configured state between
/// them. Previously `NarrationManager` and `MicManager` each independently
/// reconfigured the shared `AVAudioSession` with no coordination (see
/// docs/ELEVENLABS_INTEGRATION_AUDIT.md §4); later, LiveKit's own *automatic*
/// session configuration was trusted to win the handoff race on its own and did
/// not reliably do so on physical hardware (`AUIOClient_StartIO failed
/// (561145187)` / `!rec`, surfacing through LiveKit as "Audio Engine Error...
/// -3001", even with no other app code touching the session). This coordinator now
/// disables LiveKit's automatic configuration entirely and drives the session
/// manually and verifiably through `AudioHardwareController`.
///
/// Before changing this ownership model, re-read `docs/VERIFY_REC_AUDIO_FIX.md` (the
/// history of what was already tried) and run its physical-device checklist; a simulator
/// or CI pass does not prove the microphone handoff works. Changes here or to the
/// narration/microphone handoff in `StoryExperienceViewModel.swift` need a second reviewer.
@MainActor
final class AudioConversationCoordinator: ObservableObject {
    @Published private(set) var mode: AudioConversationMode = .idle
    // Human-readable AVAudioSession/LiveKit engine snapshot, refreshed on every
    // mode transition and on every system route change — developer debug overlay
    // only (fix spec item 15).
    @Published private(set) var lastAudioSessionDiagnostic: String = ""

    private let narrationManager: NarrationManager
    private let liveConversationProvider: InkyduLiveConversationProvider
    private let audioHardware: AudioHardwareController
    private var isRecordingPrewarmed = false
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?

    // `audioHardware` has no default value deliberately — `LiveKitAudioHardwareController`
    // touches `AudioManager.shared`/`AVAudioSession` for real, so every test injects
    // `FakeAudioHardwareController` instead (mirrors why `liveConversationProvider`
    // has no default value on `StoryExperienceViewModel.init`: a default expression
    // constructing a real, side-effecting type is rejected/undesirable the same way).
    init(
        narrationManager: NarrationManager,
        liveConversationProvider: InkyduLiveConversationProvider,
        audioHardware: AudioHardwareController
    ) {
        self.narrationManager = narrationManager
        self.liveConversationProvider = liveConversationProvider
        self.audioHardware = audioHardware
        observeInterruptionsAndRouteChanges()
    }

    /// Transitions into local playback, ending any live conversation first, then
    /// only reconfiguring `AVAudioSession` back to plain playback once the
    /// conversation has genuinely finished (SDK state left `.active`, LiveKit's own
    /// audio engine confirmed stopped) — reconfiguring while either is still
    /// winding down was a plausible source of the "first conversation works,
    /// second fails" physical-device symptom this fix also targets.
    func enterLocalPlayback() async {
        if mode == .elevenLabsConversation || mode == .transitioningToConversation {
            await liveConversationProvider.endSession()
        }
        mode = .transitioningToPlayback
        await disablePrewarmedRecordingIfNeeded()
        await waitForLiveKitEngineToStop()
        do {
            try audioHardware.configureForPlayback()
        } catch {
            lastAudioSessionDiagnostic = "Failed to restore playback session: \(error.localizedDescription)"
        }
        mode = .localPlayback
        refreshDiagnostic()
    }

    /// Transitions into a live conversation. PAUSES local narration first (never
    /// stops/destroys an `AVAudioPlayer` — narration must resume from its exact
    /// saved position; a live `AVSpeechSynthesizer` utterance IS fully stopped,
    /// since pausing it leaves its own internal audio engine warm and holding the
    /// input/output hardware path, a plausible contributor to the physical -3001
    /// failure — see `NarrationManager.pauseForLiveConversation`), then explicitly
    /// configures `AVAudioSession` for recording and verifies a real microphone
    /// input route exists BEFORE ever starting the conversation — LiveKit's
    /// automatic configuration is no longer trusted to do this implicitly.
    func enterLiveConversation(context: StoryConversationContext) async throws {
        narrationManager.pauseForLiveConversation()
        mode = .transitioningToConversation

        try audioHardware.configureForRecording()
        guard audioHardware.hasValidInputRoute() else {
            throw AudioHandoffError.noValidInputRoute
        }
        refreshDiagnostic()

        // Pre-warms the microphone capture pipeline in this calmer, isolated
        // moment — session already configured and settled, no Room handshake
        // racing it — rather than letting LiveKit start the engine for the first
        // time under the time pressure of the connect flow itself, which is
        // exactly when the physical failure was observed.
        try await audioHardware.setRecordingAlwaysPreparedMode(true)
        isRecordingPrewarmed = true

        try await liveConversationProvider.prepare(context: context)
        mode = .elevenLabsConversation
        refreshDiagnostic()
    }

    /// The exact debug assertion the fix spec requires immediately before any
    /// microphone-unmute attempt (`beginChildTurn()`/`setMuted(false)`) — never
    /// trusts that a category set moments ago is still in effect; a route change
    /// or interruption could have reset it in between.
    func assertReadyForMicrophoneUnmute() throws {
        guard audioHardware.isConfiguredForRecording() else {
            throw AudioHandoffError.sessionNotConfiguredForRecording
        }
    }

    /// Safe transition mode between the two active modes — no audio, no mic. Used
    /// for teardown paths (e.g. a superseded/stale Ask Inkydu attempt, or a 429
    /// retry) that don't want to immediately reassert local-playback ownership.
    func enterIdle() async {
        if mode == .elevenLabsConversation || mode == .transitioningToConversation {
            await liveConversationProvider.endSession()
        }
        await disablePrewarmedRecordingIfNeeded()
        await waitForLiveKitEngineToStop()
        mode = .idle
        refreshDiagnostic()
    }

    /// DEBUG-only: proves LiveKit's local recording engine can actually start on
    /// this device/session, entirely independent of ElevenLabs — isolates "local
    /// iOS audio input is broken" from "ElevenLabs conversation lifecycle is
    /// broken" (fix spec item 6/16, "Test Audio Input"). Never touches the
    /// network or the Agent. Real hardware calls only run when a developer taps
    /// the debug button; no automated test invokes this.
    func runAudioInputSmokeTest() async -> [String] {
        var lines: [String] = []
        func record(_ stage: String, _ passed: Bool, detail: String? = nil) {
            let mark = passed ? "PASS" : "FAIL"
            lines.append(detail.map { "\(mark) — \(stage): \($0)" } ?? "\(mark) — \(stage)")
        }

        guard audioHardware.hasMicrophonePermission() else {
            record("Microphone permission", false, detail: "denied")
            return lines
        }
        record("Microphone permission", true)

        narrationManager.pauseForLiveConversation()
        record("Pause local narration", true)

        do {
            try audioHardware.configureForRecording()
        } catch {
            record("Configure playAndRecord/voiceChat", false, detail: String(describing: error))
            try? audioHardware.configureForPlayback()
            if narrationManager.isPaused { narrationManager.resume() }
            return lines
        }

        guard audioHardware.hasValidInputRoute() else {
            record("Confirm input route", false, detail: audioHardware.diagnosticsSnapshot())
            try? audioHardware.configureForPlayback()
            if narrationManager.isPaused { narrationManager.resume() }
            return lines
        }
        record("Configure playAndRecord/voiceChat + confirm input route", true, detail: audioHardware.diagnosticsSnapshot())

        do {
            try audioHardware.startLocalRecording()
        } catch {
            let code = (error as NSError).code
            let fourCC = AudioSessionDiagnostics.fourCC(code)
            record("Start LiveKit local recording", false, detail: "\(error.localizedDescription) [code=\(code)\(fourCC.isEmpty ? "" : " \(fourCC)")]")
            try? audioHardware.configureForPlayback()
            if narrationManager.isPaused { narrationManager.resume() }
            return lines
        }

        let deadline = Date().addingTimeInterval(2)
        while !audioHardware.isEngineRunning, Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        record("LiveKit engine running", audioHardware.isEngineRunning)

        do {
            try audioHardware.stopLocalRecording()
            record("Stop LiveKit local recording", true)
        } catch {
            record("Stop LiveKit local recording", false, detail: String(describing: error))
        }

        do {
            try audioHardware.configureForPlayback()
            record("Restore local playback session", true)
        } catch {
            record("Restore local playback session", false, detail: String(describing: error))
        }

        if narrationManager.isPaused {
            narrationManager.resume()
        }

        return lines
    }

    private func disablePrewarmedRecordingIfNeeded() async {
        guard isRecordingPrewarmed else { return }
        isRecordingPrewarmed = false
        try? await audioHardware.setRecordingAlwaysPreparedMode(false)
    }

    private func waitForLiveKitEngineToStop(timeout: TimeInterval = 2) async {
        let deadline = Date().addingTimeInterval(timeout)
        while audioHardware.isEngineRunning, Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    private func refreshDiagnostic() {
        lastAudioSessionDiagnostic = audioHardware.diagnosticsSnapshot()
    }

    // MARK: - Interruptions / route changes (fix spec item 10)

    private func observeInterruptionsAndRouteChanges() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
            Task { @MainActor [weak self] in
                self?.handleInterruption(type)
            }
        }
        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDiagnostic()
            }
        }
    }

    private func handleInterruption(_ type: AVAudioSession.InterruptionType) {
        switch type {
        case .began:
            // Never attempt new microphone publishing while genuinely interrupted
            // (e.g. a phone call) — pausing narration is a safe no-op even if no
            // conversation is active.
            narrationManager.pause()
        case .ended:
            // Reactivate whichever side actually owns audio right now — never
            // blindly force one category, since a real interruption can end while
            // either side is the legitimate current owner.
            do {
                switch mode {
                case .elevenLabsConversation, .transitioningToConversation:
                    try audioHardware.configureForRecording()
                case .localPlayback, .idle, .transitioningToPlayback:
                    try audioHardware.configureForPlayback()
                }
            } catch {
                lastAudioSessionDiagnostic = "Failed to reconfigure after interruption: \(error.localizedDescription)"
            }
            refreshDiagnostic()
        @unknown default:
            break
        }
    }

    deinit {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        if let routeChangeObserver {
            NotificationCenter.default.removeObserver(routeChangeObserver)
        }
    }
}
