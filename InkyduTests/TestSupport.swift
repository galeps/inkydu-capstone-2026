import XCTest
@testable import Inkydu

/// Polls `condition` until it's true or `timeout` elapses — used throughout this suite
/// instead of fixed sleeps, since the exact duration of async work (Combine publisher
/// hops, Task scheduling) isn't worth hardcoding and guessing wrong makes tests either
/// flaky or slow.
@MainActor
func waitUntil(
    timeout: TimeInterval = 3.0,
    _ condition: () -> Bool
) async {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition(), Date() < deadline {
        try? await Task.sleep(nanoseconds: 20_000_000)
    }
}

/// A ChildTurnPolicy with very short ceilings, for tests that need to observe a genuine
/// "no speech arrived" timeout without waiting through the real ~20s production value.
extension ChildTurnPolicy {
    static let forTesting = ChildTurnPolicy(
        initialSpeechWaitSafetyCeiling: 0.5,
        agentReadySafetyCeiling: 2.0
    )
}
