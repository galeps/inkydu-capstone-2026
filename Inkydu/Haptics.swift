import UIKit

/// Subtle haptic feedback only (item #25H) — Ask Inkydu tap, selecting a fallback
/// answer, story completion. No games/points/rewards attached to these; they're just a
/// tactile confirmation that a tap registered.
enum Haptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
