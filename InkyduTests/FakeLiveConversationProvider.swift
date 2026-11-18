import Combine
@testable import Inkydu

/// Test double for InkyduLiveConversationProvider — lets AudioConversationCoordinator's
/// mutual-exclusion behavior and StoryExperienceViewModel's listening-readiness/
/// transcript-race handling be tested without any real network/microphone session.
@MainActor
final class FakeLiveConversationProvider: InkyduLiveConversationProvider {
    private(set) var isReady = false
    private(set) var connectionState: LiveConversationConnectionState = .idle
    private(set) var agentState: LiveConversationAgentState = .listening

    private let agentStateSubject = PassthroughSubject<LiveConversationAgentState, Never>()
    private let transcriptSubject = PassthroughSubject<String, Never>()
    private let agentReadySubject = PassthroughSubject<Void, Never>()
    private let errorSubject = PassthroughSubject<String, Never>()

    private(set) var prepareCallCount = 0
    private(set) var endSessionCallCount = 0
    private(set) var beginChildTurnCallCount = 0
    var shouldThrowOnPrepare = false
    /// Simulates a slow/in-flight connection — lets a test observe state at a point
    /// where `prepare()` has started but not yet resolved (e.g. to prove nothing
    /// unmutes the microphone before the conversation is genuinely ready).
    var prepareDelayNanoseconds: UInt64 = 0
    /// Simulates the real, physically-observed "Failed to toggle microphone: Audio
    /// Engine Error" — `beginChildTurn()` succeeding at the transport level
    /// (`prepare()`) but failing specifically at the mic-unmute step.
    var shouldThrowOnBeginChildTurn = false
    struct BeginChildTurnFailure: Error {}
    /// When true, `prepare` never fires `onAgentReady` on its own — tests simulating a
    /// stuck/never-ready connection call `simulateAgentReady()` themselves, or don't,
    /// to exercise the safety-ceiling timeout.
    var autoFiresAgentReady = true
    /// Fired at the end of `beginChildTurn()` — lets a test simulate "the child's
    /// speech arrives the instant the mic unmutes," the worst case for the transcript
    /// race this type exists to test. A subscription that starts even a beat late would
    /// lose a transcript sent from this hook.
    var onBeginChildTurn: (() -> Void)?

    var agentStatePublisher: AnyPublisher<LiveConversationAgentState, Never> {
        agentStateSubject.eraseToAnyPublisher()
    }

    var latestUserTranscriptPublisher: AnyPublisher<String, Never> {
        transcriptSubject.eraseToAnyPublisher()
    }

    var agentReadyPublisher: AnyPublisher<Void, Never> {
        agentReadySubject.eraseToAnyPublisher()
    }

    var errorPublisher: AnyPublisher<String, Never> {
        errorSubject.eraseToAnyPublisher()
    }

    struct PrepareFailure: Error {}

    /// Fired at the very start of `prepare()`, before anything else — lets a test
    /// snapshot state (e.g. `FakeAudioHardwareController.callOrder`) to prove
    /// audio-session configuration happened before the conversation started, not
    /// after or concurrently.
    var onPrepare: (() -> Void)?

    func prepare(context: StoryConversationContext) async throws {
        onPrepare?()
        prepareCallCount += 1
        if prepareDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: prepareDelayNanoseconds)
        }
        if shouldThrowOnPrepare {
            throw PrepareFailure()
        }
        connectionState = .active
        if autoFiresAgentReady {
            isReady = true
            agentReadySubject.send(())
        }
    }

    func beginChildTurn() async throws {
        beginChildTurnCallCount += 1
        onBeginChildTurn?()
        if shouldThrowOnBeginChildTurn {
            throw BeginChildTurnFailure()
        }
    }

    func mute() async {}

    func endChildTurn() async {}

    func updateStoryContext(_ context: StoryConversationContext) async {}

    func endSession() async {
        isReady = false
        endSessionCallCount += 1
        connectionState = .ended
    }

    func simulateAgentState(_ state: LiveConversationAgentState) {
        agentState = state
        agentStateSubject.send(state)
    }

    func simulateUserTranscript(_ text: String) {
        transcriptSubject.send(text)
    }

    func simulateAgentReady() {
        isReady = true
        agentReadySubject.send(())
    }

    func simulateError(_ message: String) {
        errorSubject.send(message)
    }
}
