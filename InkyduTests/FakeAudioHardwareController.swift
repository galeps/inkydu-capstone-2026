@testable import Inkydu

/// Test double for `AudioHardwareController` — lets `AudioConversationCoordinator`'s
/// manual session-lifecycle ordering (configure-before-connect, verify-before-unmute,
/// teardown-before-reconfigure) be tested deterministically without ever touching
/// real `AVAudioSession` or LiveKit's real audio engine. Per the fix spec: "No
/// physical AVAudioEngine test is required in GitHub CI" — this is how that's true
/// even though `AudioConversationCoordinator` now owns real hardware calls in
/// production.
@MainActor
final class FakeAudioHardwareController: AudioHardwareController {
    private(set) var callOrder: [String] = []

    var shouldFailConfigureForRecording = false
    var shouldReportNoValidInputRoute = false
    var shouldFailStartLocalRecording = false
    var microphonePermissionGranted = true
    var isConfiguredForRecordingValue = false
    var isEngineRunningValue = false
    var recordingAlwaysPreparedMode = false

    struct ConfigureFailure: Error {}
    struct StartRecordingFailure: Error {}

    func hasMicrophonePermission() -> Bool {
        microphonePermissionGranted
    }

    func configureForPlayback() throws {
        callOrder.append("configureForPlayback")
        isConfiguredForRecordingValue = false
    }

    func configureForRecording() throws {
        callOrder.append("configureForRecording")
        if shouldFailConfigureForRecording {
            throw ConfigureFailure()
        }
        isConfiguredForRecordingValue = true
    }

    func hasValidInputRoute() -> Bool {
        callOrder.append("hasValidInputRoute")
        return !shouldReportNoValidInputRoute
    }

    func isConfiguredForRecording() -> Bool {
        callOrder.append("isConfiguredForRecording")
        return isConfiguredForRecordingValue
    }

    var isEngineRunning: Bool {
        isEngineRunningValue
    }

    func setRecordingAlwaysPreparedMode(_ enabled: Bool) async throws {
        callOrder.append("setRecordingAlwaysPreparedMode(\(enabled))")
        recordingAlwaysPreparedMode = enabled
    }

    func startLocalRecording() throws {
        callOrder.append("startLocalRecording")
        if shouldFailStartLocalRecording {
            throw StartRecordingFailure()
        }
        isEngineRunningValue = true
    }

    func stopLocalRecording() throws {
        callOrder.append("stopLocalRecording")
        isEngineRunningValue = false
    }

    func diagnosticsSnapshot() -> String {
        "fake-diagnostics"
    }
}
