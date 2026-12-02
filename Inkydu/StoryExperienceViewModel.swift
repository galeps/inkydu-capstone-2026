import AVFoundation
import Combine
import Foundation
import InkyduEngine

/// Single, unified definition of what the child perceives at any moment — the fix for
/// "separate conflicting definitions of what listening means" (final-ux-stabilization
/// item #9). Every view should read this instead of combining isListening/isThinking/
/// askInkyduState/etc. itself. Deliberately has no on-screen text representation
/// (CLAUDE.md invariant 4 forbids text on the story screen); it drives animation/audio
/// cue selection only.
/// Granular connection-stage tracking for the developer debug overlay
/// (final-ask-inkydu-flow #7) — distinguishes exactly where a real connection attempt
/// stopped, instead of a single generic "trouble connecting." Never shown to a child.
enum ElevenLabsConnectionStage: String {
    case idle = "Idle"
    case checkingPrerequisites = "Checking internet/microphone"
    case startingConversation = "Starting conversation"
    case conversationActive = "Conversation active"
    case unmuting = "Unmuting"
    case waitingForAgentReady = "Waiting for Agent ready"
    case listening = "Listening"
    case agentSpeaking = "Agent speaking"
    case failed = "Failed"
}

private enum AskInkyduPreflightError: LocalizedError {
    case offline
    case microphonePermissionDenied

    var errorDescription: String? {
        switch self {
        case .offline: return "No internet connection"
        case .microphonePermissionDenied: return "Microphone permission denied"
        }
    }
}

enum ChildFacingState: Equatable {
    case reading
    case preparing
    case listening
    case thinking
    case speaking
    case tryAgain
    case choices
    case offline
}

@MainActor
final class StoryExperienceViewModel: ObservableObject {
    enum AppStage {
        case launch
        case library
        case story
        case end
    }

    private enum ListeningOutcome {
        case transcript(String)
        case genuineSilence
        case connectionFailed
    }

    @Published var appStage: AppStage = .launch
    @Published var showReadyPopup = false
    @Published var bubbleText = TeacherResponses.responseReadyToRead()
    @Published var characterMode: PenguinAnimationMode = .idle

    @Published private(set) var currentPage: StoryPage?
    @Published private(set) var isNarrationActive = false
    @Published private(set) var isNarrationPaused = false
    @Published private(set) var isNarrationMouthOpen = false
    // Fake mouth toggle for when the ElevenLabs Agent itself is speaking (Ask Inkydu, or
    // the mid-quiz story-question detour) — the Agent's TTS plays through the SDK's own
    // audio track, not through NarrationManager, so isNarrationMouthOpen never reflects
    // it. Same lightweight toggle technique NarrationManager already uses for
    // pre-rendered playback (item #25D: "use existing mouth animation more clearly while
    // Sarah responds").
    @Published private(set) var isAgentMouthOpen = false
    // Re-published from NarrationManager (same pattern as the properties above) so
    // read-along highlighting re-renders as playback advances — a plain computed
    // property reading narrationManager directly would not trigger SwiftUI updates,
    // since narrationManager is a separate ObservableObject.
    @Published private(set) var narrationPlaybackTime: TimeInterval = 0
    @Published private(set) var isThinking = false
    @Published private(set) var isMicrophoneMuted = false
    @Published private(set) var isOnline = true
    // Internal sub-state of "about to listen but not yet confirmed ready" — feeds
    // childFacingState's `.preparing` case. Not read directly by any view.
    @Published private var listeningPhase: ListeningPhase = .idle
    // Last (intent, confidence, safety) triple from the engine, developer debug overlay
    // only (ContentView.DebugOverlayView) — never read by any child-facing logic.
    @Published private(set) var lastEngineDebugSnapshot: String?
    // Set whenever NarrationManager falls back to on-device AVSpeechSynthesizer instead
    // of pre-rendered Sarah audio — developer debug overlay only (item #24: "issue a
    // DEBUG warning so missing Sarah assets/online failures can be found before demo").
    @Published private(set) var lastNarrationUsedLocalFallback = false
    // The actual ElevenLabs failure, sanitized to its description only — developer
    // debug overlay only (final-ask-inkydu-flow #6/#7). Never surfaced to the child;
    // `handleAskInkyduFailure`'s own spoken line is the only child-facing response to
    // any failure here, regardless of what this says.
    @Published private(set) var lastSanitizedElevenLabsError: String?
    // Numeric code of the last audio-related failure (NSError.code), whenever one
    // is available — developer debug overlay only, decoded to its FourCC form
    // (e.g. 561145187 -> "!rec") when printable, for the exact class of physical
    // failure this fix targets (definitive-livekit-audio item 15).
    @Published private(set) var lastAudioErrorCode: Int?
    // Result of the developer-only "Test ElevenLabs Connection" debug action
    // (final-ask-inkydu-flow #6/#7) — proves the smallest possible connection without
    // navigating through a story.
    @Published private(set) var debugConnectionTestStatus: String?
    // Result of the developer-only "Test Audio Input" debug action
    // (definitive-livekit-audio item 6/16) — proves LiveKit's local recording
    // engine can start on this device at all, entirely independent of ElevenLabs.
    @Published private(set) var debugAudioInputTestStatus: String?
    // Real-time granular stage of the current/last Ask Inkydu connection attempt
    // (final-ask-inkydu-flow #7) — set at every actual boundary in tapAskInkydu's own
    // code, not simulated after the fact.
    @Published private(set) var connectionStage: ElevenLabsConnectionStage = .idle

    // "Ask Inkydu" live-conversation state — entirely separate from the scheduled
    // comprehension-question flow above, which shares the same ElevenLabs connection
    // for speech capture but keeps grading and page progression 100% local/
    // deterministic (see docs/ELEVENLABS_AGENT_CONFIG.md). The view renders this state;
    // it never decides page progression from it.
    @Published private(set) var askInkyduState: StoryConversationState = .idle
    // Large touch-target fallback answer buttons — shown after a second unclear/silent
    // attempt on an interaction page so no structured question ever dead-ends. Empty
    // means "not showing." Fed into the exact same deterministic evaluation path as a
    // spoken answer (see selectFallbackChoice).
    @Published private(set) var fallbackChoices: [String] = []
    @Published private(set) var huntTarget: HuntTarget?
    @Published private(set) var isHuntHintVisible = false
    @Published private(set) var isHuntFallback = false
    private var sceneTask: Task<Void, Never>?
    private var pendingSceneReply: InkyduTurnPlan?
    private var guideTask: Task<Void, Never>?
    private var audioResetTask: Task<Void, Never>?
    private var playbackGeneration = UUID()

    private enum ListeningPhase: Equatable {
        case idle
        case preparing
        case listening
    }

    /// The one field views should read to decide animation/visual state. See
    /// `ChildFacingState`'s doc comment.
    var childFacingState: ChildFacingState {
        if !isOnline, listeningPhase != .idle || askInkyduState != .idle {
            return .offline
        }
        if !fallbackChoices.isEmpty {
            return .choices
        }
        if isThinking || askInkyduState == .understanding {
            return .thinking
        }
        if listeningPhase == .listening || askInkyduState == .listening {
            return .listening
        }
        if listeningPhase == .preparing
            || askInkyduState == .preparingConversation
            || askInkyduState == .pausedForChildQuestion {
            return .preparing
        }
        if isNarrationActive || askInkyduState == .agentSpeaking {
            return .speaking
        }
        return .reading
    }

    let controller = StoryController()
    let narrationManager: NarrationManager
    let conversationCoordinator: AudioConversationCoordinator
    let networkMonitor = NetworkMonitor()

    private let aiTeacherService = AITeacherService()
    private let liveConversationProvider: InkyduLiveConversationProvider
    private let childTurnPolicy: ChildTurnPolicy

    private var agentMouthToggleTask: Task<Void, Never>?
    private var sessionProfile = StorySessionProfile()
    private var cancellables: Set<AnyCancellable> = []
    private var hasHeardAgentSpeakThisTurn = false
    private var currentStoryFileName: String?
    // Every listening turn (scheduled question or its mid-quiz question detour) gets a
    // fresh UUID. Any async callback (transcript arrival, timeout, agent-ready, error)
    // checks its captured id against this before touching UI/audio state — a stale
    // result from a superseded turn (page changed, muted, another turn started) is
    // silently discarded rather than acting on behalf of a turn that no longer exists.
    // This is the actual fix for "I didn't hear you" firing outside a genuine listening
    // state (final-ux-stabilization item #5).
    private var activeInteractionID: UUID?
    // A fresh UUID per "Ask Inkydu" attempt (distinct from `activeInteractionID`, which
    // covers only the scheduled-comprehension listening flow). `askInkyduState`/
    // `currentPage?.id` alone were previously used as the "is this still my attempt"
    // check at each async checkpoint, but two different attempts on the same page can
    // legitimately share the same `askInkyduState` value (e.g. both sitting at
    // `.preparingConversation`) — this closes that aliasing gap. A concrete case this
    // prevents: an in-flight `enterLiveConversation()` that is superseded by
    // `endAskInkyduConversation()` (child backs out mid-connect) must not, on finally
    // resolving, silently flip `AudioConversationCoordinator.mode` back to
    // `.elevenLabsConversation` after teardown already completed.
    private var askInkyduSessionID: UUID?
    private var askWasNarrating = false

    // init sets up bindings. `liveConversationProvider` has no default value: a
    // default expression that constructs `ElevenLabsConversationProvider()` (a
    // `@MainActor` type) is rejected by the compiler as "called in a synchronous
    // nonisolated context" — default argument expressions don't inherit the
    // initializer's own actor isolation. `ContentView` passes it explicitly instead.
    // `childTurnPolicy` (a plain, non-isolated struct) keeps its default; tests inject
    // a much shorter one so genuine-silence tests don't block on the real ~20s ceiling.
    // `audioHardware` also has no default value, for the same reason: tests inject
    // `FakeAudioHardwareController` so no test ever touches real `AVAudioSession`
    // or LiveKit's real audio engine (fix spec: "No physical AVAudioEngine test is
    // required in GitHub CI"); production (`ContentView`) passes
    // `LiveKitAudioHardwareController()` explicitly.
    init(
        liveConversationProvider: InkyduLiveConversationProvider,
        childTurnPolicy: ChildTurnPolicy = .default,
        audioHardware: AudioHardwareController,
        narrationManager: NarrationManager? = nil
    ) {
        let narrationManager = narrationManager ?? NarrationManager()
        self.narrationManager = narrationManager
        self.liveConversationProvider = liveConversationProvider
        self.childTurnPolicy = childTurnPolicy
        self.conversationCoordinator = AudioConversationCoordinator(
            narrationManager: narrationManager,
            liveConversationProvider: liveConversationProvider,
            audioHardware: audioHardware
        )
        let coordinator = self.conversationCoordinator
        narrationManager.isOwnedByLocalPlayback = { [weak coordinator] in
            guard let coordinator else { return true }
            return coordinator.mode == .localPlayback || coordinator.mode == .idle
        }
        bindManagers()
    }

    #if DEBUG
    /// Test-only seam: jumps directly to a specific page without playing through
    /// intervening pages' narration audio. Never called by production UI code — gated
    /// out of Release builds entirely.
    func debugJumpToPage(id: String) {
        guard let index = controller.pages.firstIndex(where: { $0.id == id }) else { return }
        while controller.currentPageIndex < index { controller.goToNextPage() }
        while controller.currentPageIndex > index { controller.goToPreviousPage() }
        currentPage = controller.currentPage
        narrationManager.stop()
    }

    /// Layout preview only: uses the actual authored target and production hint view.
    /// Does not speak, open a microphone, or advance the scene reducer.
    func debugPreviewHuntHint() {
        guard let target = currentPage?.hunt else { return }
        huntTarget = target
        isHuntHintVisible = true
    }
    #endif

    // whether the back nav control should be enabled — restored per the "restore
    // icon-only forward/back controls" fix; removed in an earlier pass along with
    // ArrowButton, which was the wrong resolution of the "no next buttons" reading
    // (see CLAUDE.md invariant 4).
    var canGoBack: Bool {
        controller.canGoBack
    }

    // Real measured word timings for the current page's narration, if this exact page
    // has been aligned (see scripts/generate_narration_alignments.py). Nil for any page
    // without alignment data — ReadAlongTextView falls back to plain text in that case.
    var currentPageWordTimings: [WordTiming]? {
        guard let page = currentPage, let storyID = currentStoryFileName else { return nil }
        return NarrationTimingLoader.load(storyID: storyID, pageID: page.id)
    }

    var currentStoryID: String? {
        currentStoryFileName
    }

    // Child-friendly page progress (item #25F: "small dots / tiny book-progress
    // indicator," never a score).
    var currentPageIndex: Int {
        controller.currentPageIndex
    }

    var totalPageCount: Int {
        controller.pages.count
    }

    // MARK: - Developer debug overlay accessors (ContentView.DebugOverlayView only)

    var debugConnectionStateDescription: String {
        switch liveConversationProvider.connectionState {
        case .idle: return "Disconnected"
        case .connecting: return "Connecting"
        case .active: return "Connected"
        case .ended: return "Disconnected"
        case .error(let message): return "Error: \(message)"
        }
    }

    var debugAgentStateDescription: String {
        switch liveConversationProvider.agentState {
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking"
        }
    }

    var debugMicrophonePermissionDescription: String {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return "Granted"
        case .denied: return "Denied"
        case .undetermined: return "Undetermined"
        @unknown default: return "Unknown"
        }
    }

    var debugAudioModeDescription: String {
        switch conversationCoordinator.mode {
        case .idle: return "Idle"
        case .localPlayback: return "Local"
        case .transitioningToConversation: return "Transition→Conversation"
        case .elevenLabsConversation: return "Conversation"
        case .transitioningToPlayback: return "Transition→Local"
        }
    }

    // Raw AVAudioSession/LiveKit engine state at the moment the debug overlay
    // reads it (definitive-livekit-audio item 15) — surfaces exactly what the
    // manual configuration actually produced (category/mode/route/engine state),
    // not just Inkydu's own `conversationCoordinator.mode` intent, so a
    // session-ownership mismatch is visible on a physical device without a
    // debugger attached.
    var debugAudioSessionDescription: String {
        "\(AudioSessionDiagnostics.snapshot()) owner=\(debugAudioModeDescription)"
    }

    // Decodes `lastAudioErrorCode` to its FourCC form when printable (e.g.
    // 561145187 -> "!rec") — the exact class of code the physical -3001 failure
    // traced back to.
    var debugLastAudioErrorDescription: String? {
        guard let lastAudioErrorCode else { return nil }
        let fourCC = AudioSessionDiagnostics.fourCC(lastAudioErrorCode)
        return fourCC.isEmpty ? "\(lastAudioErrorCode)" : "\(lastAudioErrorCode) (\(fourCC))"
    }

    var debugCurrentInteractionTypeDescription: String {
        guard let page = currentPage else { return "(none)" }
        guard let interaction = StoryInteractionFactory.resolvedInteraction(for: page) else {
            return "none (ordinary page)"
        }
        if interaction.expectedAnswer != nil { return "structured question" }
        if !interaction.choices.isEmpty { return "choices" }
        return "open prompt"
    }

    var debugHighlightedWordIndex: Int? {
        guard let timings = currentPageWordTimings, !timings.isEmpty else { return nil }
        for (index, timing) in timings.enumerated() {
            if narrationPlaybackTime >= timing.start && narrationPlaybackTime < timing.end {
                return index
            }
        }
        return nil
    }

    /// Navigation help uses local approved lines. It never connects or opens a mic.
    /// Story-screen questions continue through the existing Ask Inkydu flow.
    func tapGuide(_ context: InkyduGuideContext) {
        guard appStage != .story else { return }
        guideTask?.cancel()
        if narrationManager.isSpeaking {
            narrationManager.stop()
            return
        }
        let generation = playbackGeneration
        let stage = appStage
        guideTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.audioResetTask?.value
            guard !Task.isCancelled, self.playbackGeneration == generation,
                  self.appStage == stage, self.appStage != .story else { return }
            let line = InkyduEngine().line(for: context.templateKey)
            self.narrationManager.speak(line.text, style: .prompt)
        }
    }

    func stopGuide() {
        guideTask?.cancel()
        guideTask = nil
        guard appStage != .story else { return }
        narrationManager.stop()
    }

    // opens library screen
    func openLibrary() {
        stopAllAudioAndTasks()
        controller.reset()
        currentPage = nil
        showReadyPopup = false
        bubbleText = TeacherResponses.responseLibraryPrompt()
        sessionProfile = StorySessionProfile()
        appStage = .library
        refreshCharacterMode()
    }

    // starts a book
    func startBook(named fileName: String) {
        stopAllAudioAndTasks()
        currentStoryFileName = fileName
        controller.loadStoryJSON(named: fileName)
        narrationManager.speechReplacements = controller.speechReplacements
        controller.startStory()
        currentPage = controller.currentPage

        guard currentPage != nil else {
            bubbleText = TeacherResponses.responseBookUnavailable()
            appStage = .library
            refreshCharacterMode()
            return
        }

        showReadyPopup = true
        bubbleText = TeacherResponses.responseReadyToRead()
        sessionProfile = StorySessionProfile()
        appStage = .story
        refreshCharacterMode()
    }

    // begins playback after ready
    func beginStoryPlayback() {
        showReadyPopup = false
        playCurrentPageFromStart(resetAttempts: true)
    }

    // replays current page
    func replayCurrentPage() {
        playCurrentPageFromStart(resetAttempts: true)
    }

    func toggleMicrophoneMuted() {
        isMicrophoneMuted.toggle()
        if isMicrophoneMuted, listeningPhase != .idle {
            activeInteractionID = nil
            sceneTask?.cancel()
            let previousReset = audioResetTask
            audioResetTask = Task { @MainActor [conversationCoordinator] in
                await previousReset?.value
                await conversationCoordinator.enterLocalPlayback()
            }
            listeningPhase = .idle
        }
        sendScene(isMicrophoneMuted ? .muted : .unmuted)
        refreshCharacterMode()
    }

    // handles pause/play logic
    func togglePausePlay() {
        if listeningPhase != .idle {
            stopListeningEarly()
            return
        }

        if narrationManager.isPaused {
            narrationManager.resume()
            let token = controller.scene.token
            sceneTask = Task { @MainActor [weak self] in
                await self?.waitForSceneSpeechDeadline(token: token)
            }
        } else if narrationManager.isSpeaking {
            // Preserve the active target while pausing a hunt prompt; its resumed
            // completion must still be able to start listening for the target.
            cancelPendingTasks(preservingHunt: huntTarget != nil)
            narrationManager.pause()
        } else {
            replayCurrentPage()
        }
    }

    // moves to next page
    func moveToNextPage() {
        stopAllAudioAndTasks()
        controller.goToNextPage()
        currentPage = controller.currentPage

        if currentPage == nil {
            appStage = .end
            bubbleText = TeacherResponses.responseStoryFinished()
            refreshCharacterMode()
            return
        }

        showReadyPopup = false
        playCurrentPageFromStart(resetAttempts: true)
    }

    // moves to previous page — restored icon-only fallback control (see canGoBack)
    func moveToPreviousPage() {
        guard controller.canGoBack else { return }

        stopAllAudioAndTasks()
        controller.goToPreviousPage()
        currentPage = controller.currentPage
        showReadyPopup = false
        playCurrentPageFromStart(resetAttempts: true)
    }

    // returns to library
    func returnToLibrary() {
        openLibrary()
    }

    // "Read Again" from the completion screen (item #25G) — restarts the same story
    // just finished, not a generic library return.
    func restartCurrentStory() {
        guard let fileName = currentStoryFileName else {
            openLibrary()
            return
        }
        startBook(named: fileName)
    }

    // binds narration, network, and live-conversation state
    private func bindManagers() {
        narrationManager.$isSpeaking
            .receive(on: RunLoop.main)
            .sink { [weak self] isSpeaking in
                self?.isNarrationActive = isSpeaking
                self?.refreshCharacterMode()
            }
            .store(in: &cancellables)

        narrationManager.$isPaused
            .receive(on: RunLoop.main)
            .sink { [weak self] isPaused in
                self?.isNarrationPaused = isPaused
                self?.refreshCharacterMode()
            }
            .store(in: &cancellables)

        narrationManager.$isMouthOpen
            .receive(on: RunLoop.main)
            .sink { [weak self] isMouthOpen in
                self?.isNarrationMouthOpen = isMouthOpen
            }
            .store(in: &cancellables)

        narrationManager.$currentPlaybackTime
            .receive(on: RunLoop.main)
            .sink { [weak self] time in
                self?.narrationPlaybackTime = time
            }
            .store(in: &cancellables)

        narrationManager.$lastPlaybackUsedLocalFallback
            .receive(on: RunLoop.main)
            .sink { [weak self] usedFallback in
                self?.lastNarrationUsedLocalFallback = usedFallback
            }
            .store(in: &cancellables)

        networkMonitor.$isOnline
            .receive(on: RunLoop.main)
            .sink { [weak self] isOnline in
                self?.isOnline = isOnline
            }
            .store(in: &cancellables)

        liveConversationProvider.agentStatePublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] agentState in
                self?.handleAgentStateChanged(agentState)
            }
            .store(in: &cancellables)

        // Non-fatal SDK-level errors (the onError callback) can fire even without a
        // thrown exception, e.g. mid-session — captured here so the debug overlay
        // reflects them too, not just prepare()/beginChildTurn() failures.
        liveConversationProvider.errorPublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] message in
                self?.lastSanitizedElevenLabsError = message
            }
            .store(in: &cancellables)
    }

    // Page navigation resets the engine, then the host performs its narration effect.
    private func playCurrentPageFromStart(resetAttempts: Bool) {
        guard currentPage != nil else { return }
        stopAllAudioAndTasks()
        if resetAttempts { controller.resetScene(canListen: !isMicrophoneMuted) }
        sendScene(.start)
    }

    // Test/transport seams: report events, without deciding which beat follows.
    func afterNarrationFinished(for page: StoryPage) {
        guard currentPage?.id == page.id else { return }
        sendScene(.narrationFinished)
    }

    func beginListening(for page: StoryPage) {
        guard currentPage?.id == page.id else { return }
        narrationManager.stop()
        sendScene(.requestListening)
    }

    // The core sequencing fix for items #2/#3/#4: prepares to receive the child's
    // transcript BEFORE the mic becomes available (so a fast short reply like "Bear"
    // cannot be lost), only invites the child to speak once the Agent has actually
    // confirmed readiness (never immediately after beginChildTurn() returns), and uses
    // a patient safety-ceiling timeout rather than an aggressive fixed one — the
    // ceiling exists only to guarantee this can never get permanently stuck, not to
    // decide when the child is "done talking."
    private func runListeningAttempt(
        context: StoryConversationContext,
        interactionID: UUID
    ) async -> ListeningOutcome {
        await audioResetTask?.value
        guard isCurrentInteraction(interactionID) else { return .connectionFailed }
        do {
            try await conversationCoordinator.enterLiveConversation(context: context)
        } catch {
            return .connectionFailed
        }
        guard isCurrentInteraction(interactionID) else { return .connectionFailed }

        // Prepare the transcript continuation BEFORE unmuting — latestUserTranscriptPublisher
        // is already live at this point (ElevenLabsConversationProvider registers its
        // onUserTranscript callback on the config before the conversation object even
        // exists), so there is no window where the mic is live but nothing is listening
        // for its output.
        let inbox = ChildTranscriptInbox(provider: liveConversationProvider)

        do {
            // Never trusts that the category set moments ago by
            // enterLiveConversation() is still in effect — a route change or
            // interruption could have reset it in between (fix spec item 5).
            try conversationCoordinator.assertReadyForMicrophoneUnmute()
            try await liveConversationProvider.beginChildTurn()
        } catch {
            return .connectionFailed
        }
        guard isCurrentInteraction(interactionID) else { return .connectionFailed }

        await waitForAgentReady()
        guard liveConversationProvider.isReady else { return .connectionFailed }
        guard isCurrentInteraction(interactionID) else { return .connectionFailed }

        listeningPhase = .listening
        bubbleText = TeacherResponses.responseListeningPrompt()
        refreshCharacterMode()

        // The inbox was subscribed before unmute; start the silence ceiling only
        // after readiness. Slow connection setup must not consume the child's time.
        if let transcript = await waitForChildTranscript(in: inbox.stream) {
            return .transcript(transcript)
        }
        return .genuineSilence
    }

    // Waits for the SDK's official readiness signal (onAgentReady) or agentState
    // reaching .listening, whichever comes first, bounded by a safety ceiling that
    // exists only to prevent a permanently stuck "preparing" state (invariant 5) — never
    // used as the primary readiness signal.
    private func waitForAgentReady() async {
        if liveConversationProvider.isReady { return }
        let ceiling = childTurnPolicy.agentReadySafetyCeiling
        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor [liveConversationProvider] in
                for await _ in liveConversationProvider.agentReadyPublisher.values {
                    return
                }
            }
            group.addTask { @MainActor [liveConversationProvider] in
                for await state in liveConversationProvider.agentStatePublisher.values {
                    if state == .listening { return }
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(ceiling * 1_000_000_000))
            }
            await group.next()
            group.cancelAll()
        }
    }

    // Waits for a transcript, bounded by ChildTurnPolicy's patient safety ceiling — not
    // an aggressive fixed timeout. ElevenLabs' own turn-taking/VAD decides when the
    // child is actually done talking; a transcript arriving is what ends this early.
    // This ceiling only exists so a turn can never be stuck forever if no transcript
    // ever arrives at all.
    private func waitForChildTranscript(in stream: AsyncStream<String>) async -> String? {
        let ceiling = childTurnPolicy.initialSpeechWaitSafetyCeiling
        return await withTaskGroup(of: String?.self) { group in
            group.addTask {
                for await transcript in stream {
                    return transcript
                }
                return nil
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(ceiling * 1_000_000_000))
                return nil
            }
            let result = await group.next() ?? nil
            group.cancelAll()
            return result
        }
    }

    // Tears the live conversation down and returns audio ownership locally.
    private func endScheduledListening() async {
        await conversationCoordinator.enterLocalPlayback()
        listeningPhase = .idle
        refreshCharacterMode()
    }

    private func isCurrentInteraction(_ id: UUID, page: StoryPage? = nil) -> Bool {
        guard activeInteractionID == id else { return false }
        if let page { return currentPage?.id == page.id }
        return true
    }

    /// Speech and picture choices share the same engine evaluation/progression path.
    func selectFallbackChoice(_ choice: String) {
        guard currentPage != nil else { return }
        sendScene(.answerSubmitted, transcript: choice)
    }

    private func stopListeningEarly() {
        activeInteractionID = nil
        let token = controller.scene.token
        sceneTask?.cancel()
        sceneTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.endScheduledListening()
            guard self.isCurrentScene(token) else { return }
            self.sendScene(.silence, token: token)
        }
    }

    // resolves the approved reply text for a turn plan
    private func personalizedReply(from plan: InkyduTurnPlan) -> String {
        let reply = plan.spokenReply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reply.isEmpty else {
            return TeacherResponses.responseGenericConversation()
        }
        return reply
    }

    // Mirrors personalizedReply's empty-reply fallback so the pieces actually
    // spoken always match what bubbleText displays.
    private func narrationSegments(from plan: InkyduTurnPlan) -> [String] {
        let reply = plan.spokenReply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reply.isEmpty else {
            return [TeacherResponses.responseGenericConversation()]
        }
        return plan.narrationSegments
    }

    // updates character animation state: tappable while listening invites a response,
    // idle otherwise. Speaking is already communicated by mouth-open/closed image swap,
    // not a distinct animation mode (invariant 4 permits only three animations total).
    private func refreshCharacterMode() {
        characterMode = listeningPhase == .listening || (controller.scene.isHunting && controller.scene.phase != .suspended) ? .tappable : .idle
    }

    // MARK: - Ask Inkydu (speech input, locally verified template output)

    /// Entry point for the "Ask Inkydu" mic button. Pauses local narration first
    /// (exact position, never restarts — see NarrationManager.pause/resume), connects a
    /// live conversation, and only unmutes/invites the child to speak once the Agent
    /// confirms real readiness. Any failure (network, signed-URL, Agent connection)
    /// falls back to a child-friendly local line and resumes narration from the exact
    /// saved position — never a raw error, never a restart from the beginning, never a
    /// stuck state.
    func tapAskInkydu() {
        guard let page = currentPage else { return }
        guard askInkyduState == .idle || askInkyduState == .narrating || askInkyduState == .askingPrompt else { return }
        askWasNarrating = narrationManager.isSpeaking || narrationManager.isPaused
        controller.reduceScene(.suspend(preservingSpeech: askWasNarrating))

        cancelPendingTasks()
        // Invalidate any in-flight scheduled-listening attempt so its eventual
        // completion is silently discarded rather than acting after Ask Inkydu has
        // already taken over audio ownership.
        activeInteractionID = nil
        let sessionID = UUID()
        askInkyduSessionID = sessionID
        listeningPhase = .idle
        askInkyduState = .pausedForChildQuestion
        hasHeardAgentSpeakThisTurn = false
        lastSanitizedElevenLabsError = nil
        connectionStage = .checkingPrerequisites

        // Fail fast and specifically on the two most common real-world causes, rather
        // than always attempting the full connect and getting back one generic error
        // (final-ask-inkydu-flow #7) — distinguishes "no internet"/"mic denied" from an
        // actual Agent/network failure.
        if !isOnline {
            connectionStage = .failed
            Task { await handleAskInkyduFailure(for: page, error: AskInkyduPreflightError.offline, sessionID: sessionID) }
            return
        }
        if AVAudioApplication.shared.recordPermission == .denied {
            connectionStage = .failed
            Task { await handleAskInkyduFailure(for: page, error: AskInkyduPreflightError.microphonePermissionDenied, sessionID: sessionID) }
            return
        }

        let context = buildConversationContext(
            for: page,
            mode: .freeStoryQuestion
        )

        Task { @MainActor in
            await self.attemptAskInkyduConnection(page: page, context: context, sessionID: sessionID, isRetry: false)
        }
    }

    private func isCurrentAskInkyduSession(_ sessionID: UUID) -> Bool {
        askInkyduSessionID == sessionID
    }

    // A 429 ("too_many_concurrent_requests") is transient by nature, not a real
    // failure — ElevenLabs enforces a per-account concurrency limit (documented as low
    // as 2 on some tiers), and a classroom with multiple devices sharing one public
    // demo agent can realistically collide on it. Worth exactly one quick, silent retry
    // before falling back; every other error goes straight to the local fallback
    // without retrying. Physically observed on device as "Authentication failed: HTTP
    // error: 429" — real, not hypothetical.
    private func attemptAskInkyduConnection(
        page: StoryPage,
        context: StoryConversationContext,
        sessionID: UUID,
        isRetry: Bool
    ) async {
        do {
            await audioResetTask?.value
            guard isCurrentAskInkyduSession(sessionID) else { return }
            askInkyduState = .preparingConversation
            connectionStage = .startingConversation
            try await conversationCoordinator.enterLiveConversation(context: context)
            // This attempt may have been superseded (child backed out, a new attempt
            // started, page changed) while `enterLiveConversation` was in flight. If so,
            // tear the connection it just opened back down immediately rather than
            // proceeding to unmute — and never trust it to keep `mode` at
            // `.elevenLabsConversation` on behalf of a session nothing owns anymore.
            guard isCurrentAskInkyduSession(sessionID) else {
                await conversationCoordinator.enterIdle()
                return
            }
            connectionStage = .conversationActive

            let inbox = ChildTranscriptInbox(provider: liveConversationProvider)
            connectionStage = .unmuting
            // Never trusts that the category set moments ago by
            // enterLiveConversation() is still in effect — a route change or
            // interruption could have reset it in between (fix spec item 5).
            try conversationCoordinator.assertReadyForMicrophoneUnmute()
            try await liveConversationProvider.beginChildTurn()
            guard isCurrentAskInkyduSession(sessionID), askInkyduState == .preparingConversation else { return }

            connectionStage = .waitingForAgentReady
            await waitForAgentReady()
            guard liveConversationProvider.isReady else { throw ConnectionReadinessError.timedOut }
            guard isCurrentAskInkyduSession(sessionID), currentPage?.id == page.id, askInkyduState == .preparingConversation else { return }
            askInkyduState = .listening
            connectionStage = .listening
            let transcript = await waitForChildTranscript(in: inbox.stream)
            guard isCurrentAskInkyduSession(sessionID) else { return }
            await conversationCoordinator.enterLocalPlayback()
            guard isCurrentAskInkyduSession(sessionID), currentPage?.id == page.id else { return }
            let engine = InkyduEngine()
            let classification = engine.classify(transcript: transcript ?? "")
            let line = engine.selectResponse(for: TurnContext(
                intent: classification.intent, confidence: classification.confidence,
                safety: classification.safety, topicHint: classification.topicHint
            ))
            askInkyduState = .agentSpeaking
            bubbleText = line.text
            lastEngineDebugSnapshot = "intent=\(classification.intent.rawValue) confidence=\(classification.confidence.rawValue) safety=\(classification.safety.rawValue)"
            askWasNarrating = askWasNarrating && narrationManager.hasResumableNarration
            let safetyInterrupt = classification.safety != .s0Normal
            if safetyInterrupt {
                pendingSceneReply = .fallback(spokenReply: line.text)
                controller.reduceScene(.safetyEscalated)
                askWasNarrating = false
            }
            narrationManager.speakInterruption([line.text], shouldResume: { [weak self] in
                self?.isCurrentAskInkyduSession(sessionID) == true
            }, resumeInterruptedAudio: !safetyInterrupt, onFinish: { [weak self] in
                self?.askInkyduSessionID = nil
                self?.askInkyduState = .idle
                self?.connectionStage = .idle
                if safetyInterrupt { self?.sendScene(.speechFinished) }
                else { self?.resumeIdlePageAfterQuestion(for: page) }
            })
        } catch {
            guard isCurrentAskInkyduSession(sessionID) else { return }
            lastAudioErrorCode = (error as NSError).code

            let description = String(describing: error)
            let looksRateLimited = description.contains("429") || description.lowercased().contains("too_many_concurrent")

            if !isRetry, looksRateLimited {
                await conversationCoordinator.enterIdle()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard isCurrentAskInkyduSession(sessionID), currentPage?.id == page.id, askInkyduState == .preparingConversation else { return }
                await attemptAskInkyduConnection(page: page, context: context, sessionID: sessionID, isRetry: true)
                return
            }

            connectionStage = .failed
            // The actual error is never shown to the child (invariant: no raw
            // technical error reaches a child-facing surface) but IS retained,
            // sanitized to its message only, for the developer debug overlay —
            // previously this was discarded entirely, making a real connection
            // failure indistinguishable from any other (final-ask-inkydu-flow #6/#7).
            await handleAskInkyduFailure(for: page, error: error, sessionID: sessionID)
        }
    }

    /// Child-initiated end of the "Ask Inkydu" turn (e.g. tapping the mic again) — also
    /// invoked automatically once the Agent finishes speaking (see
    /// handleAgentStateChanged).
    func endAskInkyduConversation() {
        guard let page = currentPage, askInkyduSessionID != nil else { return }
        let sceneToken = controller.scene.token

        // Invalidates any Ask Inkydu attempt still in flight — its remaining
        // checkpoints will see a mismatched session id and tear themselves down
        // instead of resuming as if they still owned the conversation.
        askInkyduSessionID = nil

        Task { @MainActor in
            await liveConversationProvider.endChildTurn()
            await conversationCoordinator.enterLocalPlayback()
            guard isCurrentScene(sceneToken), askInkyduSessionID == nil else { return }
            askInkyduState = .resumingNarration
            connectionStage = .idle
            guard self.currentPage?.id == page.id else { return }
            askInkyduState = .idle
            askWasNarrating = askWasNarrating && narrationManager.hasResumableNarration
            narrationManager.resume()
            if askWasNarrating { sendScene(.resume(preservingSpeech: true)) }
            else { sendScene(.cancelQuestion) }
        }
    }

    private func handleAgentStateChanged(_ state: LiveConversationAgentState) {
        // Remote state cannot choose speech, finish a local reply, or advance a page.
        // All remote audio is disabled before the connection starts.
    }

    // Fake mouth toggle while the Agent's own TTS audio plays (item #25D) — the Agent's
    // audio plays through the SDK's own track, not NarrationManager, so there's no real
    // per-word signal to drive off; this mirrors NarrationManager's own "still talking"
    // toggle for pre-rendered playback.
    private func startAgentSpeechMouthToggle() {
        agentMouthToggleTask?.cancel()
        agentMouthToggleTask = Task { @MainActor in
            while !Task.isCancelled {
                self.isAgentMouthOpen.toggle()
                try? await Task.sleep(nanoseconds: 180_000_000)
            }
        }
    }

    private func stopAgentSpeechMouthToggle() {
        agentMouthToggleTask?.cancel()
        agentMouthToggleTask = nil
        isAgentMouthOpen = false
    }

    // Whether Ask Inkydu failed to connect OR the child ended it normally, narration
    // always resumes from its exact saved position — never a restart from the
    // beginning (final-ux-stabilization item #20's fix: this previously called
    // replayCurrentPage(), which did restart from 0).
    /// Developer-only "Test ElevenLabs Connection" action (final-ask-inkydu-flow
    /// #6/#7) — proves the smallest possible connection (connect, wait for real
    /// readiness, disconnect) without touching narration or requiring a story to be
    /// open, so a connection problem can be isolated from story/audio-session logic.
    /// Never runs as a side effect of anything else; only the debug overlay's button
    /// calls this.
    // Runs the exact same sequence a real "Ask Inkydu" attempt does, one named stage
    // at a time, reporting PASS/FAIL for each (final-ask-inkydu-flow #10) — isolates
    // exactly which stage a real connection failure stops at (network, permission,
    // Agent connect, mic unmute, ...) instead of one generic pass/fail, and never
    // navigates through a story to do it.
    func debugTestElevenLabsConnection() async {
        lastSanitizedElevenLabsError = nil
        var lines: [String] = []
        func record(_ stage: String, _ passed: Bool, detail: String? = nil) {
            let mark = passed ? "PASS" : "FAIL"
            lines.append(detail.map { "\(mark) — \(stage): \($0)" } ?? "\(mark) — \(stage)")
            debugConnectionTestStatus = lines.joined(separator: "\n")
        }

        guard isOnline else {
            record("Internet", false, detail: "offline")
            return
        }
        record("Internet", true)

        guard AVAudioApplication.shared.recordPermission != .denied else {
            record("Microphone permission", false, detail: "denied")
            return
        }
        record("Microphone permission", true, detail: debugMicrophonePermissionDescription)

        let context = StoryConversationContext(
            storyTitle: "Connection Test",
            storyID: "debug",
            pageNumber: 0,
            currentNarration: "",
            currentPrompt: nil,
            approvedCharacters: [],
            vocabularyTerms: [],
            expectedAnswer: nil,
            acceptedAliases: [],
            interactionMode: .freeStoryQuestion
        )

        // Routed through the coordinator (not liveConversationProvider.prepare()
        // directly) so this exercises the exact same manual AVAudioSession
        // configure-and-verify path a real Ask Inkydu attempt does — previously
        // this bypassed it, meaning it could report success even when a real
        // attempt would fail the recording-configuration step.
        do {
            try await conversationCoordinator.enterLiveConversation(context: context)
        } catch {
            lastSanitizedElevenLabsError = String(describing: error)
            lastAudioErrorCode = (error as NSError).code
            record("Configure recording session + start conversation", false, detail: String(describing: error))
            await conversationCoordinator.enterIdle()
            return
        }
        record("Configure recording session + start conversation", true)
        record(
            "Wait for active connection",
            liveConversationProvider.connectionState == .active,
            detail: debugConnectionStateDescription
        )
        record("Confirm audio owner", true, detail: debugAudioSessionDescription)

        do {
            try conversationCoordinator.assertReadyForMicrophoneUnmute()
            try await liveConversationProvider.beginChildTurn()
        } catch {
            lastSanitizedElevenLabsError = String(describing: error)
            lastAudioErrorCode = (error as NSError).code
            record("Attempt microphone unmute", false, detail: String(describing: error))
            await conversationCoordinator.enterLocalPlayback()
            return
        }
        record("Attempt microphone unmute", true)

        await waitForAgentReady()
        record("Confirm Agent ready", true, detail: debugAgentStateDescription)

        await liveConversationProvider.mute()
        record("Mute", true)

        await conversationCoordinator.enterLocalPlayback()
        record("End conversation + restore local playback", true, detail: debugAudioSessionDescription)

        if narrationManager.isPaused {
            narrationManager.resume()
        }
        record("Restore local narration", true)
    }

    /// Developer-only "Test Audio Input" action (definitive-livekit-audio item
    /// 6/16, TEST A) — proves LiveKit's local recording engine can actually start
    /// on this device/session, entirely independent of ElevenLabs. Run this FIRST
    /// when diagnosing a physical mic failure: if it fails, the problem is local
    /// iOS/LiveKit audio configuration, not the ElevenLabs conversation lifecycle.
    func debugTestAudioInputOnly() async {
        debugAudioInputTestStatus = "Running..."
        let lines = await conversationCoordinator.runAudioInputSmokeTest()
        debugAudioInputTestStatus = lines.joined(separator: "\n")
    }

    private func handleAskInkyduFailure(for page: StoryPage, error: Error, sessionID: UUID) async {
        guard isCurrentAskInkyduSession(sessionID) else { return }

        askInkyduState = .networkUnavailable
        lastSanitizedElevenLabsError = String(describing: error)
        lastAudioErrorCode = (error as NSError).code
        stopAgentSpeechMouthToggle()
        await conversationCoordinator.enterLocalPlayback()

        guard isCurrentAskInkyduSession(sessionID), currentPage?.id == page.id else { return }

        bubbleText = TeacherResponses.responseConnectionTrouble()
        askWasNarrating = askWasNarrating && narrationManager.hasResumableNarration
        narrationManager.speakInterruption([bubbleText], shouldResume: { [weak self] in
            self?.isCurrentAskInkyduSession(sessionID) == true
        }, onFinish: { [weak self] in
            self?.askInkyduSessionID = nil
            self?.askInkyduState = .idle
            self?.connectionStage = .idle
            self?.resumeIdlePageAfterQuestion(for: page)
        })
    }

    private func resumeIdlePageAfterQuestion(for page: StoryPage) {
        guard currentPage?.id == page.id else { return }
        sendScene(.resume(preservingSpeech: askWasNarrating))
    }

    private func buildConversationContext(
        for page: StoryPage,
        mode: StoryConversationContext.InteractionMode
    ) -> StoryConversationContext {
        let interaction = StoryInteractionFactory.resolvedInteraction(for: page)
        let storyTitle = currentStoryFileName
            .flatMap { fileName in StoryCatalog.entries.first { $0.storyFileName == fileName } }?
            .title ?? "this story"
        let storySoFar = StorySoFarContextBuilder.build(
            pages: controller.pages,
            upToIndex: controller.currentPageIndex
        )

        return StoryConversationContext(
            storyTitle: storyTitle,
            storyID: currentStoryFileName ?? "",
            pageNumber: Int(page.id) ?? 0,
            currentNarration: page.narration,
            currentPrompt: interaction?.prompt,
            approvedCharacters: controller.approvedCharacters,
            vocabularyTerms: controller.vocabularyTerms,
            expectedAnswer: interaction?.expectedAnswer,
            acceptedAliases: interaction?.answerAliases ?? [],
            interactionMode: mode,
            storySoFar: storySoFar
        )
    }

    // stops all audio and tasks
    private func stopAllAudioAndTasks() {
        playbackGeneration = UUID()
        pendingSceneReply = nil
        cancelPendingTasks()
        activeInteractionID = nil
        askInkyduSessionID = nil
        listeningPhase = .idle
        connectionStage = .idle
        stopAgentSpeechMouthToggle()
        narrationManager.stop()
        isThinking = false
        askInkyduState = .idle
        refreshCharacterMode()

        // Tears down any live conversation regardless of which flow started it
        // (scheduled listening or Ask Inkydu) — navigation always fully resets audio.
        let previousReset = audioResetTask
        audioResetTask = Task { @MainActor [conversationCoordinator] in
            await previousReset?.value
            await conversationCoordinator.enterIdle()
        }
    }

    // Cancel host work without changing the engine's scene or replay identity.
    private func cancelPendingTasks(preservingHunt: Bool = false) {
        guideTask?.cancel(); guideTask = nil
        sceneTask?.cancel(); sceneTask = nil
        if !preservingHunt {
            huntTarget = nil; isHuntHintVisible = false; isHuntFallback = false
        }
    }

    // MARK: - Scene effects (decisions live in InkyduEngine.SceneFSM)

    private func sendScene(_ event: SceneFSM.Event, token: SceneFSM.Token? = nil,
                           transcript: String? = nil) {
        guard currentPage != nil else { return }
        let effects = controller.reduceScene(event, token: token)
        syncScenePresentation()
        guard !effects.isEmpty else { return }
        sceneTask?.cancel()
        sceneTask = nil
        activeInteractionID = nil
        isThinking = false
        let currentToken = controller.scene.token
        for effect in effects { performSceneEffect(effect, token: currentToken, transcript: transcript) }
    }

    private func isCurrentScene(_ token: SceneFSM.Token) -> Bool {
        appStage == .story && currentPage != nil && controller.scene.token == token
    }

    private func syncScenePresentation() {
        let scene = controller.scene
        let awaitingHuntSpeech = [.huntPrompt, .huntHint, .huntFallback].contains(scene.phase)
            && !narrationManager.isSpeaking
        let hunting = scene.isHunting && scene.phase != .suspended && !awaitingHuntSpeech
        huntTarget = hunting ? currentPage?.hunt : nil
        isHuntHintVisible = hunting && [.hint, .fallback].contains(scene.state)
        isHuntFallback = hunting && scene.state == .fallback
        fallbackChoices = scene.phase == .choices ? currentPage?.interaction?.choices ?? [] : []
        refreshCharacterMode()
    }

    private func performSceneEffect(_ effect: SceneFSM.Effect, token: SceneFSM.Token,
                                    transcript: String?) {
        guard let page = currentPage else { return }
        switch effect {
        case .speak(let speech):
            sceneTask = Task { @MainActor [weak self] in
                guard let self else { return }
                await self.audioResetTask?.value
                await self.endScheduledListening()
                guard !Task.isCancelled, self.isCurrentScene(token) else { return }
                let (texts, style) = self.sceneSpeech(speech, for: page)
                self.bubbleText = texts.joined(separator: " ")
                self.narrationManager.speakSequence(texts, style: style) { [weak self] in
                    self?.sendScene(.speechFinished, token: token)
                }
                self.syncScenePresentation()
                // A transport watchdog reports failure; the engine decides recovery.
                await self.waitForSceneSpeechDeadline(token: token)
            }
        case .listenForComment, .listenForHunt:
            let interactionID = UUID()
            activeInteractionID = interactionID
            listeningPhase = .preparing
            refreshCharacterMode()
            let hunting = effect == .listenForHunt
            sceneTask = Task { @MainActor [weak self] in
                guard let self else { return }
                if hunting && (!self.isOnline || self.isMicrophoneMuted) {
                    guard self.isCurrentScene(token) else { return }
                    self.listeningPhase = .idle
                    self.sendScene(.inputUnavailable, token: token)
                    return
                }
                let context = self.buildConversationContext(for: page, mode: .scheduledComprehension)
                let outcome = await self.runListeningAttempt(context: context, interactionID: interactionID)
                guard !Task.isCancelled, self.isCurrentScene(token),
                      self.isCurrentInteraction(interactionID, page: page) else { return }
                await self.endScheduledListening()
                guard !Task.isCancelled, self.isCurrentScene(token) else { return }
                switch outcome {
                case .transcript(let text):
                    if hunting { self.handleHuntTranscript(text, token: token) }
                    else { self.sendScene(.answerSubmitted, token: token, transcript: text) }
                case .genuineSilence: self.sendScene(.silence, token: token)
                case .connectionFailed: self.sendScene(.connectionFailed, token: token)
                }
            }
        case .evaluateAnswer:
            guard let transcript else { return }
            isThinking = true
            let attemptCount = controller.scene.answerAttempts
            sceneTask = Task { @MainActor [weak self] in
                guard let self else { return }
                let plan = await self.aiTeacherService.planTurn(page: page,
                    childUtterance: transcript, sessionProfile: self.sessionProfile, attemptCount: attemptCount)
                guard !Task.isCancelled, self.isCurrentScene(token) else { return }
                self.pendingSceneReply = plan
                self.sessionProfile.record(plan: plan)
                self.lastEngineDebugSnapshot = "intent=\(plan.debugIntent ?? "?") confidence=\(plan.debugConfidence ?? "?") safety=\(plan.debugSafety ?? "?")"
                self.sendScene(.replyReady(self.sceneReply(from: plan)), token: token)
            }
        case .showChoices:
            bubbleText = StoryInteractionFactory.resolvedInteraction(for: page)?.prompt ?? ""
        case .wait(let seconds):
            sceneTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
                catch { return }
                guard let self, self.isCurrentScene(token) else { return }
                self.sendScene(.timerExpired, token: token)
            }
        case .monitorSpeech:
            sceneTask = Task { @MainActor [weak self] in
                await self?.waitForSceneSpeechDeadline(token: token)
            }
        case .advancePage: moveToNextPage()
        case .replayPage: replayCurrentPage()
        }
    }

    private func waitForSceneSpeechDeadline(token: SceneFSM.Token) async {
        let limit = max(40, narrationManager.duration + 5)
        do { try await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000)) }
        catch { return }
        guard !Task.isCancelled, isCurrentScene(token), controller.scene.phase != .suspended else { return }
        narrationManager.stop()
        sendScene(.speechFailed, token: token)
    }

    private func sceneReply(from plan: InkyduTurnPlan) -> SceneFSM.Reply {
        if let safety = plan.debugSafety, safety != Safety.s0Normal.rawValue { return .safety }
        if plan.shouldRepeatPage { return .repeatPage }
        if plan.wantsFollowUpQuestion { return .followUp }
        if plan.isCorrect { return .correct }
        if plan.shouldAdvance { return .advance }
        if plan.childIntent == .askQuestion, controller.scene.interaction == .gradedQuestion { return .detour }
        if plan.teachingMove == .revealAnswer { return .reveal }
        return .respond
    }

    private func sceneSpeech(_ speech: SceneFSM.Speech, for page: StoryPage) -> ([String], NarrationStyle) {
        let interaction = StoryInteractionFactory.resolvedInteraction(for: page)
        switch speech {
        case .narration: return ([page.narration], .story)
        case .prompt: return ([interaction?.prompt ?? TeacherResponses.responseHandsFreePrompt()], .prompt)
        case .reply:
            return (pendingSceneReply.map(narrationSegments(from:)) ?? [TeacherResponses.responseGenericConversation()], .feedback)
        case .patientRetry: return ([TeacherResponses.responsePatientRetry()], .feedback)
        case .unclear: return ([TeacherResponses.responseSpeechUnclear()], .feedback)
        case .connectionFailure: return ([TeacherResponses.responseConnectionTrouble()], .feedback)
        case .reveal: return ([interaction?.answerReveal ?? TeacherResponses.responseRevealAnswer()], .feedback)
        case .huntPrompt: return ([huntLine(.huntPrompt)], .prompt)
        case .huntHint: return ([huntLine(.huntHint)], .prompt)
        case .huntContinue: return ([huntLine(.huntContinue)], .feedback)
        case .huntSuccess: return ([huntLine(.huntSuccess)], .feedback)
        }
    }

    private func handleHuntTranscript(_ text: String, token: SceneFSM.Token) {
        let engine = InkyduEngine()
        let classification = engine.classify(transcript: text)
        if classification.safety != .s0Normal {
            let line = engine.selectResponse(for: TurnContext(intent: classification.intent,
                confidence: classification.confidence, safety: classification.safety))
            pendingSceneReply = .fallback(spokenReply: line.text)
            sendScene(.replyReady(.safety), token: token)
        } else {
            sendScene(OinkyHuntBeat.classify(text) == .found ? .foundTarget : .unsuccessfulAttempt, token: token)
        }
    }

    private func huntLine(_ slot: TemplateSlot) -> String {
        InkyduEngine().line(for: TemplateKey(move: .clarifyMove, context: .slot(slot))).text
    }

    func tapHunt(x: Double, y: Double) {
        guard let target = huntTarget, target.contains(x: x, y: y) else { return }
        sendScene(.foundTarget)
    }

    func tapMascotToContinue() {
        guard isHuntFallback else { return }
        sendScene(.continueTapped)
    }
}
