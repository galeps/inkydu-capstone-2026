import Foundation

/// Authoritative scene progression. The host performs effects and reports their
/// completion with the captured token. No audio, timers, transcript, or UI is stored.
public struct SceneFSM: Equatable, Sendable {
    public enum State: String, CaseIterable, Sendable {
        case narration, comment, hunt, hint, fallback, continuing, safeProtocol
    }
    public enum Phase: String, CaseIterable, Sendable {
        case narration, prompt, listening, evaluating, reply, patientRetry, unclear
        case connectionFailure, reveal, huntPrompt, huntListening, huntHint, huntFallback
        case huntSuccess, waiting, retryDelay, choices, suspended, finished
    }
    public enum Interaction: Sendable { case none, observation, openQuestion, gradedQuestion }
    public enum Speech: Sendable { case narration, prompt, reply, patientRetry, unclear
        case connectionFailure, reveal, huntPrompt, huntHint, huntContinue, huntSuccess }
    public enum Effect: Equatable, Sendable {
        case speak(Speech), listenForComment, listenForHunt, evaluateAnswer
        case showChoices, wait(Double), monitorSpeech, advancePage, replayPage
    }
    /// Finite adapter result, never generated text. Safety is checked before normal actions.
    public enum Reply: Sendable { case correct, advance, respond, reveal, repeatPage, followUp, detour, safety }
    public enum Event: Sendable {
        case start, narrationFinished, speechFinished, speechFailed, requestListening, answerSubmitted
        case replyReady(Reply), silence, connectionFailed, inputUnavailable, timerExpired
        case commentFinished, foundTarget, unsuccessfulAttempt, fallbackExpired, continueTapped
        case safetyEscalated, muted, unmuted, suspend(preservingSpeech: Bool)
        case resume(preservingSpeech: Bool), cancelQuestion
    }
    public struct Token: Equatable, Sendable {
        private let scene: UUID
        private let revision: UInt64
        fileprivate init(scene: UUID, revision: UInt64) { self.scene = scene; self.revision = revision }
    }
    private enum AfterReply: Sendable { case complete, retry, reveal, prompt, replay, linger, offerChoices }

    public private(set) var state: State = .narration
    public private(set) var phase: Phase = .narration
    public private(set) var answerAttempts = 0
    public private(set) var silenceAttempts = 0
    public private(set) var clarificationAttempts = 0
    public let interaction: Interaction
    public let hasChoices: Bool
    public let hasHunt: Bool
    public var hasComment: Bool { interaction != .none }
    public var token: Token { Token(scene: identity, revision: revision) }
    public var isHunting: Bool { [.hunt, .hint, .fallback].contains(state) }
    private let identity = UUID()
    private var revision: UInt64 = 0
    private var started = false
    private var afterReply: AfterReply = .complete
    private var suspendedPhase: Phase?
    private var waitDuration: Double = 0
    private var canListen = true

    public init(interaction: Interaction, hasChoices: Bool, hasHunt: Bool) {
        self.interaction = interaction; self.hasChoices = hasChoices; self.hasHunt = hasHunt
    }
    public init(hasComment: Bool, hasHunt: Bool) {
        self.init(interaction: hasComment ? .openQuestion : .none, hasChoices: false, hasHunt: hasHunt)
    }

    /// Duplicate, stale, and out-of-order completions are no-ops, including after replay
    /// of the same page ID. Suspended speech keeps its completion token so prerecorded
    /// narration can resume at its original position after an Ask Inkydu interruption.
    @discardableResult
    public mutating func reduce(_ event: Event, token expected: Token? = nil) -> [Effect] {
        guard expected == nil || expected == token else { return [] }
        var next = self
        guard let effects = next.transition(event) else { return [] }
        switch event {
        case .suspend(preservingSpeech: true), .resume(preservingSpeech: true): break
        case .muted, .unmuted:
            if !effects.isEmpty { next.revision &+= 1 }
        default: next.revision &+= 1
        }
        self = next
        return effects
    }

    /// Beat-level convenience for content consumers; app orchestration uses effects.
    @discardableResult
    public mutating func advance(_ event: Event) -> State { reduce(event); return state }

    private mutating func transition(_ event: Event) -> [Effect]? {
        if case .safetyEscalated = event {
            state = .safeProtocol; phase = .reply; afterReply = .complete; suspendedPhase = nil
            return [.speak(.reply)]
        }
        if case .replyReady(.safety) = event {
            state = .safeProtocol; phase = .reply; afterReply = .complete; suspendedPhase = nil
            return [.speak(.reply)]
        }
        if case .suspend(let preservingSpeech) = event {
            guard phase != .suspended, phase != .finished else { return nil }
            suspendedPhase = phase
            phase = .suspended
            // The flag is validated by the host against actual paused audio.
            _ = preservingSpeech
            return []
        }
        if case .resume(let preservingSpeech) = event {
            guard phase == .suspended, let saved = suspendedPhase else { return nil }
            suspendedPhase = nil; phase = saved
            if preservingSpeech { return [.monitorSpeech] }
            return resumeEffects()
        }
        if case .cancelQuestion = event {
            guard phase != .finished, state != .safeProtocol else { return nil }
            if phase == .suspended { phase = suspendedPhase ?? .narration; suspendedPhase = nil }
            if isHunting { state = .continuing }
            return wait(3.2)
        }
        guard phase != .suspended, phase != .finished else { return nil }
        if state == .safeProtocol {
            switch (phase, event) {
            case (.reply, .speechFinished), (.reply, .speechFailed): return wait(1.4)
            case (.waiting, .timerExpired): phase = .finished; return [.advancePage]
            default: return nil
            }
        }
        switch event {
        case .start:
            guard phase == .narration, !started else { return nil }
            started = true
            return [.speak(.narration)]
        case .narrationFinished:
            guard phase == .narration else { return nil }
            return finishNarration()
        case .speechFinished, .speechFailed:
            switch phase {
            case .narration: return finishNarration()
            case .prompt:
                if !canListen { return wait(2.8) }
                phase = .listening; return [.listenForComment]
            case .reply:
                switch afterReply {
                case .complete: return wait(1.4)
                case .retry:
                    if !canListen { return wait(2) }
                    phase = .retryDelay; waitDuration = 0.7; return [.wait(0.7)]
                case .reveal: phase = .reveal; return [.speak(.reveal)]
                case .prompt: return prompt()
                case .replay: phase = .finished; return [.replayPage]
                case .linger: return wait(canListen ? 5 : 2)
                case .offerChoices:
                    phase = .choices; waitDuration = 15; return [.showChoices, .wait(15)]
                }
            case .patientRetry: phase = .listening; return [.listenForComment]
            case .unclear:
                phase = .choices; waitDuration = 15; return [.showChoices, .wait(15)]
            case .connectionFailure:
                if hasChoices { phase = .choices; waitDuration = 15; return [.showChoices, .wait(15)] }
                return wait(4)
            case .reveal: return wait(1.4)
            case .huntPrompt, .huntHint:
                phase = .huntListening
                return canListen ? [.listenForHunt] : [.wait(8)]
            case .huntFallback: phase = .waiting; waitDuration = 8; return [.wait(8)]
            case .huntSuccess: return wait(1.4)
            default: return nil
            }
        case .requestListening:
            guard hasComment, [.narration, .comment].contains(state) else { return nil }
            state = .comment
            if !canListen { return wait(2.8) }
            phase = .listening; return [.listenForComment]
        case .answerSubmitted:
            guard hasComment, [.narration, .comment].contains(state) else { return nil }
            state = .comment; phase = .evaluating; silenceAttempts = 0
            return [.evaluateAnswer]
        case .replyReady(let reply):
            guard phase == .evaluating else { return nil }
            phase = .reply
            switch reply {
            case .correct: answerAttempts = 0; afterReply = .complete
            case .advance: afterReply = .complete
            case .repeatPage: afterReply = .replay
            case .followUp, .detour:
                clarificationAttempts = min(clarificationAttempts + 1, 2)
                afterReply = clarificationAttempts < 2 ? .prompt : (hasChoices ? .offerChoices : .complete)
            case .reveal: afterReply = .reveal
            case .respond:
                if interaction == .gradedQuestion {
                    answerAttempts = min(answerAttempts + 1, 2)
                    afterReply = answerAttempts >= 2 ? .reveal : .retry
                } else { afterReply = .linger }
            case .safety: break // handled before normal flow
            }
            return [.speak(.reply)]
        case .silence:
            if isHunting { return unsuccessfulHunt() }
            guard phase == .listening else { return nil }
            if interaction == .observation { return wait(0.3) }
            silenceAttempts = min(silenceAttempts + 1, 2)
            if silenceAttempts < 2 { phase = .patientRetry; return [.speak(.patientRetry)] }
            if hasChoices { phase = .unclear; return [.speak(.unclear)] }
            phase = .reveal; return [.speak(.reveal)]
        case .connectionFailed:
            if isHunting { return unsuccessfulHunt() }
            guard phase == .listening else { return nil }
            phase = .connectionFailure; return [.speak(.connectionFailure)]
        case .inputUnavailable:
            if isHunting, phase == .huntListening { return [.wait(8)] }
            guard phase == .listening else { return nil }
            phase = .connectionFailure; return [.speak(.connectionFailure)]
        case .timerExpired:
            switch phase {
            case .retryDelay: phase = .listening; return [.listenForComment]
            case .huntListening: return unsuccessfulHunt()
            case .waiting, .choices:
                if state == .comment { return finishComment() }
                state = .continuing; phase = .finished; return [.advancePage]
            default: return nil
            }
        case .commentFinished:
            guard state == .comment else { return nil }
            return finishComment()
        case .foundTarget:
            guard isHunting else { return nil }
            state = .continuing; phase = .huntSuccess; return [.speak(.huntSuccess)]
        case .unsuccessfulAttempt:
            guard isHunting else { return nil }
            return unsuccessfulHunt()
        case .fallbackExpired, .continueTapped:
            guard state == .fallback else { return nil }
            state = .continuing; phase = .finished; return [.advancePage]
        case .muted:
            canListen = false
            if phase == .listening { return wait(2.8) }
            if phase == .huntListening { return [.wait(8)] }
            return []
        case .unmuted:
            canListen = true
            if state == .comment && [.waiting, .retryDelay].contains(phase) { return prompt() }
            return []
        default: return nil
        }
    }

    private mutating func prompt() -> [Effect] {
        phase = .prompt; return [.speak(.prompt)]
    }
    private mutating func wait(_ seconds: Double) -> [Effect] {
        phase = .waiting; waitDuration = seconds; return [.wait(seconds)]
    }
    private mutating func finishNarration() -> [Effect] {
        started = true
        if hasComment {
            state = .comment
            return canListen ? prompt() : wait(2.8)
        }
        if hasHunt { return startHunt() }
        state = .continuing; return wait(3.2)
    }
    private mutating func finishComment() -> [Effect] {
        if hasHunt { return startHunt() }
        state = .continuing; phase = .finished; return [.advancePage]
    }
    private mutating func startHunt() -> [Effect] {
        state = .hunt; phase = .huntPrompt; return [.speak(.huntPrompt)]
    }
    private mutating func unsuccessfulHunt() -> [Effect] {
        switch state {
        case .hunt: state = .hint; phase = .huntHint; return [.speak(.huntHint)]
        case .hint: state = .fallback; phase = .huntFallback; return [.speak(.huntContinue)]
        case .fallback: state = .continuing; phase = .finished; return [.advancePage]
        default: return []
        }
    }
    private mutating func resumeEffects() -> [Effect] {
        if state == .safeProtocol { return phase == .reply ? [.speak(.reply)] : wait(1.4) }
        if isHunting {
            if state == .fallback { phase = .huntFallback; return [.speak(.huntContinue)] }
            phase = state == .hint ? .huntHint : .huntPrompt
            return [.speak(state == .hint ? .huntHint : .huntPrompt)]
        }
        switch phase {
        case .narration: return finishNarration()
        case .waiting, .choices: return phase == .choices ? [.showChoices, .wait(waitDuration)] : [.wait(waitDuration)]
        case .retryDelay: return [.wait(waitDuration)]
        case .reply: return [.speak(.reply)]
        case .reveal: return [.speak(.reveal)]
        default: return hasComment ? prompt() : wait(3.2)
        }
    }
}
