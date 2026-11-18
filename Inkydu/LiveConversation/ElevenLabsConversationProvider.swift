import Combine
import ElevenLabs
import Foundation
import LiveKit

enum ConnectionReadinessError: LocalizedError {
    case timedOut
    case endedBeforeActive
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .timedOut: return "Connection did not become active in time"
        case .endedBeforeActive: return "Connection ended before becoming active"
        case .failed(let message): return message
        }
    }
}

/// Real implementation of `InkyduLiveConversationProvider` using the official ElevenLabs
/// Swift SDK (https://github.com/elevenlabs/elevenlabs-swift-sdk, added via SPM).
///
/// API surface used here was confirmed against the SDK's live documentation
/// (Documentation/Usage.md) on 2026-08-08 — see docs/ELEVENLABS_INTEGRATION_AUDIT.md.
/// If a future SDK version renames these members, this is the one file that needs
/// updating; nothing else in the app imports `ElevenLabs` directly.
@MainActor
final class ElevenLabsConversationProvider: ObservableObject, InkyduLiveConversationProvider {
    static let captureEngineAvailability = AudioEngineAvailability(isInputAvailable: true, isOutputAvailable: false)
    var isReady: Bool { connectionState == .active }
    @Published private(set) var connectionState: LiveConversationConnectionState = .idle
    @Published private(set) var agentState: LiveConversationAgentState = .listening

    var agentStatePublisher: AnyPublisher<LiveConversationAgentState, Never> {
        $agentState.eraseToAnyPublisher()
    }

    var latestUserTranscriptPublisher: AnyPublisher<String, Never> {
        userTranscriptSubject.eraseToAnyPublisher()
    }

    var agentReadyPublisher: AnyPublisher<Void, Never> {
        agentReadySubject.eraseToAnyPublisher()
    }

    var errorPublisher: AnyPublisher<String, Never> {
        errorSubject.eraseToAnyPublisher()
    }

    private let userTranscriptSubject = PassthroughSubject<String, Never>()
    private let agentReadySubject = PassthroughSubject<Void, Never>()
    private let errorSubject = PassthroughSubject<String, Never>()
    private var conversation: Conversation?
    private var cancellables: Set<AnyCancellable> = []
    private let connectionMode: ElevenLabsConnectionMode?

    init(connectionMode: ElevenLabsConnectionMode? = nil) {
        self.connectionMode = connectionMode
    }

    func prepare(context: StoryConversationContext) async throws {
        // Enforce template-only speech BEFORE the SDK can connect or subscribe.
        // Disabling its output device closes the race where a remote answer could
        // play before a transcript callback tears the conversation down. Local
        // AVAudioPlayer/AVSpeechSynthesizer narration uses a separate output path.
        try AudioManager.shared.setEngineAvailability(
            Self.captureEngineAvailability
        )
        connectionState = .connecting

        // Callbacks are registered on the config BEFORE the conversation is created —
        // this is what actually fixes the transcript race (item #3 of the final UX
        // pass): onUserTranscript starts firing the instant the SDK has anything to
        // report, with no window where the mic could be live but nothing is listening
        // for its output yet. Subscribing to a `$messages` property after the fact (the
        // previous approach) left exactly that window open.
        let config = ConversationConfig(
            onAgentReady: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.agentReadySubject.send(())
                }
            },
            onError: { [weak self] error in
                Task { @MainActor [weak self] in
                    self?.errorSubject.send(error.localizedDescription)
                }
            },
            onUserTranscript: { [weak self] text, _ in
                let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { return }
                Task { @MainActor [weak self] in
                    self?.userTranscriptSubject.send(cleaned)
                }
            }
        )

        let conversation: Conversation
        switch connectionMode ?? .current {
        case .publicAgent(let agentID):
            // No backend, no signed URL, no key on device — safe only because this
            // agent has enable_auth: false (verified live; see
            // InkyduDemoConfiguration's doc comment).
            conversation = try await ElevenLabs.startConversation(
                agentId: agentID,
                config: config
            )
        case .privateSignedURL:
            conversation = try await ElevenLabs.startConversation(
                tokenProvider: {
                    try await InkyduBackendClient.fetchSignedURL()
                },
                config: config
            )
        }

        self.conversation = conversation
        observe(conversation)

        try await conversation.updateContext(context.formattedForAgent)
        // The conversation connects with the mic live by default; the coordinator is
        // the one authoritative place deciding when a child should actually be heard
        // (invariant: LOCAL_PLAYBACK and ELEVENLABS_CONVERSATION never run at once), so
        // this starts muted and only unmutes in beginChildTurn().
        try await conversation.setMuted(true)

        // `connectionState` was previously forced to `.active` here unconditionally,
        // regardless of what `conversation.$state` (observed above) actually reported.
        // That let `prepare()` return "successfully" even if the underlying LiveKit
        // room hadn't genuinely finished connecting yet — beginChildTurn()'s
        // setMuted(false) could then race the real connection setup, a plausible
        // contributor to the physically-observed -3001 mic-toggle failure. Now this
        // waits for the SDK's own reported state to reach `.active` before returning.
        try await waitUntilActive()
    }

    // Bounded wait for the real, SDK-reported connection state — never an assumption.
    // The ceiling exists only so a stuck/never-active connection fails fast with a
    // clear error (invariant 5: never stall) rather than letting the caller attempt a
    // microphone unmute against a connection that never became ready.
    private func waitUntilActive(timeout: TimeInterval = 5) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            switch connectionState {
            case .active:
                return
            case .error(let message):
                throw ConnectionReadinessError.failed(message)
            case .ended:
                throw ConnectionReadinessError.endedBeforeActive
            case .idle, .connecting:
                break
            }
            if Date() >= deadline {
                throw ConnectionReadinessError.timedOut
            }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    func beginChildTurn() async throws {
        try await conversation?.setMuted(false)
    }

    func mute() async {
        try? await conversation?.setMuted(true)
    }

    func endChildTurn() async {
        try? await conversation?.setMuted(true)
    }

    func updateStoryContext(_ context: StoryConversationContext) async {
        try? await conversation?.updateContext(context.formattedForAgent)
    }

    func endSession() async {
        guard let conversation else { return }
        await conversation.endConversation()
        // Waits for the SDK's own `$state` (observed below, still subscribed at
        // this point) to genuinely leave `.active` before tearing down local
        // bookkeeping — a plausible source of the physically-observed "first Ask
        // Inkydu conversation works, a second one fails" symptom was a new
        // conversation starting before the previous one's room/engine teardown had
        // actually finished. Bounded so a stuck disconnect can never hang here
        // (invariant 5: never stall).
        let deadline = Date().addingTimeInterval(2)
        while connectionState == .active, Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        self.conversation = nil
        cancellables.removeAll()
        connectionState = .ended
    }

    private func observe(_ conversation: Conversation) {
        conversation.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                switch state {
                case .idle:
                    self?.connectionState = .idle
                case .connecting:
                    self?.connectionState = .connecting
                case .active:
                    self?.connectionState = .active
                case .ended:
                    self?.connectionState = .ended
                case .error(let error):
                    self?.connectionState = .error(error.localizedDescription)
                }
            }
            .store(in: &cancellables)

        conversation.$agentState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                switch state {
                case .listening:
                    self?.agentState = .listening
                case .speaking:
                    self?.agentState = .speaking
                case .thinking:
                    self?.agentState = .thinking
                }
            }
            .store(in: &cancellables)

        // Deliberately not subscribing to conversation.$messages here — logging or
        // storing child transcript text is exactly what invariant 3 (no child data
        // persisted, ever) forbids, and the onUserTranscript callback above already
        // supplies the one value the app is allowed to read.
    }
}
