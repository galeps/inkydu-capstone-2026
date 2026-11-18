import Combine
import Foundation

enum LiveConversationConnectionState: Equatable {
    case idle
    case connecting
    case active
    case ended
    case error(String)
}

enum LiveConversationAgentState: Equatable {
    case listening
    case thinking
    case speaking
}

/// Abstraction over the live-conversation backend so `AudioConversationCoordinator`/
/// `StoryExperienceViewModel` never depend on the ElevenLabs SDK directly — keeps the
/// SDK swappable and makes the coordinator's mutual-exclusion logic testable with a
/// fake implementation instead of a real network+microphone session.
protocol InkyduLiveConversationProvider: AnyObject {
    var isReady: Bool { get }
    var connectionState: LiveConversationConnectionState { get }
    var agentState: LiveConversationAgentState { get }
    var agentStatePublisher: AnyPublisher<LiveConversationAgentState, Never> { get }
    // Emits the child's recognized speech as soon as the SDK reports it (registered via
    // ConversationConfig's onUserTranscript callback BEFORE the conversation is created,
    // not by subscribing to a property after the fact — see ElevenLabsConversationProvider
    // for why that ordering matters) — used transiently to feed local InkyduEngine
    // evaluation. Never persisted, never logged (invariant 3): the caller reads one
    // value and discards it.
    var latestUserTranscriptPublisher: AnyPublisher<String, Never> { get }
    // Fires once the SDK confirms the Agent's audio pipeline is truly live (its
    // onAgentReady callback) — distinct from `prepare()` returning, which only means the
    // WebSocket handshake completed. The child must never be invited to speak before
    // this fires (or agentState reaches .listening, whichever comes first).
    var agentReadyPublisher: AnyPublisher<Void, Never> { get }
    // Non-fatal SDK-level errors (the onError callback) — surfaced for the offline/error
    // child-facing state and the developer debug overlay, never shown as raw text to a
    // child.
    var errorPublisher: AnyPublisher<String, Never> { get }

    func prepare(context: StoryConversationContext) async throws
    func beginChildTurn() async throws
    func mute() async
    func endChildTurn() async
    func updateStoryContext(_ context: StoryConversationContext) async
    func endSession() async
}

/// Subscribe synchronously before unmuting, including a transcript emitted from
/// inside beginChildTurn(). AsyncSequence's first iteration otherwise starts late.
@MainActor
final class ChildTranscriptInbox {
    let stream: AsyncStream<String>
    private var subscription: AnyCancellable?
    private let continuation: AsyncStream<String>.Continuation

    init(provider: InkyduLiveConversationProvider) {
        var captured: AsyncStream<String>.Continuation!
        stream = AsyncStream(bufferingPolicy: .bufferingNewest(1)) { captured = $0 }
        continuation = captured
        subscription = provider.latestUserTranscriptPublisher.sink { text in
            captured.yield(text)
        }
    }

    deinit {
        subscription?.cancel()
        continuation.finish()
    }
}
