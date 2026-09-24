import AVFoundation
import Foundation
import LiveKit

/// Thrown when a step in the manual audio-session handoff can't proceed safely —
/// never a raw AVAudioSession/LiveKit error surfacing directly, always this
/// specific, attributable failure.
enum AudioHandoffError: LocalizedError {
    case noValidInputRoute
    case sessionNotConfiguredForRecording

    var errorDescription: String? {
        switch self {
        case .noValidInputRoute:
            return "No valid microphone input route is available"
        case .sessionNotConfiguredForRecording:
            return "Audio session is not configured for recording (category/mode mismatch immediately before microphone enable)"
        }
    }
}

/// Abstraction over the raw `AVAudioSession`/LiveKit `AudioManager` calls
/// `AudioConversationCoordinator` needs. Exists solely so the coordinator's
/// ownership/ordering logic (which state transitions happen in which order) can be
/// tested deterministically — `InkyduTests` injects `FakeAudioHardwareController`
/// so no test ever touches real `AVAudioSession` or LiveKit's real audio engine
/// (physical hardware behavior can only be verified on a real device, never CI).
@MainActor
protocol AudioHardwareController: AnyObject {
    func hasMicrophonePermission() -> Bool
    func configureForPlayback() throws
    func configureForRecording() throws
    func hasValidInputRoute() -> Bool
    func isConfiguredForRecording() -> Bool
    var isEngineRunning: Bool { get }
    func setRecordingAlwaysPreparedMode(_ enabled: Bool) async throws
    func startLocalRecording() throws
    func stopLocalRecording() throws
    func diagnosticsSnapshot() -> String
}

/// Real implementation, used everywhere outside tests. Owns every direct
/// `AVAudioSession`/`AudioManager.shared` touchpoint in the app — per the fix
/// spec's "there must ultimately be ONE deterministic owner of AVAudioSession
/// transitions," this and `AudioConversationCoordinator` (which holds this) are
/// that owner. `NarrationManager` still drives its own `AVAudioPlayer`/
/// `AVSpeechSynthesizer`, but only touches `AVAudioSession` via this same
/// controller's `configureForPlayback()` path (see `NarrationManager.speak`/
/// `resume`), gated by `isOwnedByLocalPlayback`.
@MainActor
final class LiveKitAudioHardwareController: AudioHardwareController {
    init() {
        // Physical iPad testing showed the microphone failing to start
        // (`AUIOClient_StartIO failed (561145187)` / `!rec`, surfacing through
        // LiveKit as "Audio Engine Error... -3001") even after removing this app's
        // own conflicting `AVAudioSession.setActive(false)` call and leaving
        // LiveKit's automatic configuration enabled. Since automatic configuration
        // still didn't reliably win the handoff race against `NarrationManager`'s
        // own session use, this switches to fully manual, deterministic
        // configuration instead — done ONCE here, before any Room ever connects.
        // LiveKit's own docs: "It is recommended to set this value before
        // connecting to a room." Never toggled back and forth between turns.
        AudioManager.shared.audioSession.isAutomaticConfigurationEnabled = false
    }

    func hasMicrophonePermission() -> Bool {
        AVAudioApplication.shared.recordPermission != .denied
    }

    func configureForPlayback() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    func configureForRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker])
        try session.setActive(true)
    }

    func hasValidInputRoute() -> Bool {
        let session = AVAudioSession.sharedInstance()
        return session.isInputAvailable
            && !(session.availableInputs ?? []).isEmpty
            && !session.currentRoute.inputs.isEmpty
    }

    func isConfiguredForRecording() -> Bool {
        let session = AVAudioSession.sharedInstance()
        return session.category == .playAndRecord && session.mode == .voiceChat && session.isInputAvailable
    }

    var isEngineRunning: Bool {
        AudioManager.shared.isEngineRunning
    }

    func setRecordingAlwaysPreparedMode(_ enabled: Bool) async throws {
        try await AudioManager.shared.setRecordingAlwaysPreparedMode(enabled)
    }

    func startLocalRecording() throws {
        try AudioManager.shared.startLocalRecording()
    }

    func stopLocalRecording() throws {
        try AudioManager.shared.stopLocalRecording()
    }

    func diagnosticsSnapshot() -> String {
        AudioSessionDiagnostics.snapshot()
    }
}

/// Rich, human-readable `AVAudioSession`/LiveKit engine state for the developer
/// debug overlay (fix spec item 15) — never shown to a child.
enum AudioSessionDiagnostics {
    static func snapshot() -> String {
        let session = AVAudioSession.sharedInstance()
        let category = session.category.rawValue.replacingOccurrences(of: "AVAudioSessionCategory", with: "")
        let mode = session.mode.rawValue.replacingOccurrences(of: "AVAudioSessionMode", with: "")
        let inputNames = (session.availableInputs ?? [])
            .map { "\($0.portName)(\($0.portType.rawValue))" }
            .joined(separator: ",")
        let routeIn = session.currentRoute.inputs.map(\.portName).joined(separator: ",")
        let routeOut = session.currentRoute.outputs.map(\.portName).joined(separator: ",")

        return "cat=\(category) mode=\(mode) isInputAvailable=\(session.isInputAvailable) "
            + "availableInputs=[\(inputNames.isEmpty ? "none" : inputNames)] "
            + "routeIn=[\(routeIn.isEmpty ? "none" : routeIn)] routeOut=[\(routeOut.isEmpty ? "none" : routeOut)] "
            + "sampleRate=\(String(format: "%.0f", session.sampleRate)) "
            + "ioBufferDuration=\(String(format: "%.4f", session.ioBufferDuration)) "
            + "liveKitEngineRunning=\(AudioManager.shared.isEngineRunning) "
            + "recordingAlwaysPrepared=\(AudioManager.shared.isRecordingAlwaysPreparedMode) "
            + "micMuted=\(AudioManager.shared.isMicrophoneMuted)"
    }

    /// Decodes a raw OSStatus/ADM error code into its four-character-code form
    /// when printable — e.g. 561145187 -> "!rec" (Apple's cannotStartRecording),
    /// the exact code the physical-device -3001 failure traced back to. Returns
    /// an empty string for codes with no printable FourCC representation.
    static func fourCC(_ code: Int) -> String {
        guard code != 0 else { return "" }
        // Reinterpret as an unsigned 32-bit pattern before extracting bytes —
        // a plain arithmetic `>>` on a negative `Int` (most real OSStatus codes,
        // e.g. -3001 itself) sign-extends and produces the wrong bytes.
        let unsigned = UInt32(bitPattern: Int32(truncatingIfNeeded: code))
        let bytes: [UInt8] = [
            UInt8((unsigned >> 24) & 0xFF),
            UInt8((unsigned >> 16) & 0xFF),
            UInt8((unsigned >> 8) & 0xFF),
            UInt8(unsigned & 0xFF),
        ]
        guard bytes.allSatisfy({ (0x20...0x7E).contains($0) }) else { return "" }
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }
}
