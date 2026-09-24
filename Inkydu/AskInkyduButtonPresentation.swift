import Foundation

/// Pure presentation logic for the ONE child-facing conversational control
/// (final-ask-inkydu-flow #2/#29). Extracted out of the SwiftUI view itself so it's
/// directly unit-testable — a real behavioral guarantee like "a tap can never start a
/// second, competing conversation turn" should not only be verifiable by eye.
enum AskInkyduButtonPresentation {
    /// Disabled only while the Agent's own reply is actively playing (item #29:
    /// "disable mic interaction while Sarah/Agent speaks") or a scheduled comprehension
    /// question already owns the microphone (childFacingState shows
    /// listening/preparing/thinking while askInkyduState is still .idle, meaning Ask
    /// Inkydu itself didn't cause it) — a tap must never start a second, competing
    /// conversation turn.
    static func isInteractive(childFacingState: ChildFacingState, askInkyduState: StoryConversationState) -> Bool {
        if askInkyduState == .agentSpeaking { return false }
        if askInkyduState == .idle,
           childFacingState == .listening || childFacingState == .preparing || childFacingState == .thinking {
            return false
        }
        return true
    }

    static func label(for childFacingState: ChildFacingState) -> String {
        switch childFacingState {
        case .preparing: return "Getting ready..."
        case .listening: return "I'm listening!"
        case .thinking: return "Hmm..."
        default: return "Ask Inkydu"
        }
    }

    static func iconName(for childFacingState: ChildFacingState) -> String {
        switch childFacingState {
        case .preparing: return "ellipsis"
        case .thinking: return "sparkles"
        default: return "mic.fill"
        }
    }
}
