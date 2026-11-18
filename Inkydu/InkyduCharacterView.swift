import SwiftUI

/// Exactly the two mascot-relevant animations from invariant 4's three-animation
/// allowance (`idle` = "subtle idle pulse", `tappable` = "soft tappable pulse"). The third
/// allowed animation, "gentle illustration highlight", applies to the story illustration
/// itself, not the mascot — it has no owner yet pending the Oinky Hunt hint ladder
/// (`docs/ROADMAP.md` P2), so it isn't implemented here. There is no `.speaking`,
/// `.thinking`, or `.celebrating` case anymore: mouth-open/closed image swap (driven by
/// `isMouthOpen`) already communicates speaking without a distinct animation, and
/// thinking/celebrating no longer get their own bespoke motion (dots/confetti) since
/// that would be a fourth and fifth animation beyond what invariant 4 allows.
enum PenguinAnimationMode: Equatable {
    case idle
    case tappable
}

struct InkyduCharacterView: View {
    let mode: PenguinAnimationMode
    let isMouthOpen: Bool
    /// Outer frame edge length, in points. Callers compute this proportionally to the
    /// screen's smaller dimension (phone vs. tablet, per docs/Inkydu_Overview.md's
    /// "identical layout, scaling proportionally" rule) — every metric below is a fixed
    /// fraction of this one value, not a hardcoded absolute, so the mascot keeps reading
    /// as "thumb-sized" regardless of device.
    let size: CGFloat

    @State private var isPulseExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if mode == .tappable && !reduceMotion {
                tappablePulseRings
            }

            Ellipse()
                .fill(Color.black.opacity(0.15))
                .frame(width: size * 0.6, height: size * 0.1)
                .offset(y: size * 0.34)

            Image(isMouthOpen ? "inkyduMouthOpen" : "inkyduMouthClosed")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.84, height: size * 0.84)
                .scaleEffect(!reduceMotion && mode == .idle && isPulseExpanded ? 1.04 : 1.0)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isPulseExpanded = true
            }
        }
    }

    // soft pulsing rings — the "tappable" animation, inviting a response
    private var tappablePulseRings: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                Circle()
                    .stroke(Color.blue.opacity(index == 0 ? 0.45 : 0.24), lineWidth: size * 0.04)
                    .frame(width: size * (index == 0 ? 0.76 : 0.9), height: size * (index == 0 ? 0.76 : 0.9))
                    .scaleEffect(isPulseExpanded ? 1.08 : 0.78)
                    .opacity(isPulseExpanded ? 0.12 : 0.45)
            }
        }
    }
}

/// Thumb-sized regardless of device: a fraction of the screen's smaller dimension,
/// clamped so it never reads as too small on a compact iPhone or oversized on a large
/// iPad. Shared by the mascot itself and the invisible long-press nav target so both
/// scale together (`ContentView.swift`).
enum MascotMetrics {
    static func size(forSmallerScreenDimension smallerDimension: CGFloat) -> CGFloat {
        min(max(smallerDimension * 0.14, 84), 150)
    }
}

/// The existing blue penguin is also the local navigation guide outside stories.
/// A real button provides the same action for touch and VoiceOver.
struct InkyduGuideButton: View {
    let isMouthOpen: Bool
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            InkyduCharacterView(mode: .tappable, isMouthOpen: isMouthOpen, size: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Inkydu, your story guide")
        .accessibilityHint("Hear help for this screen. Tap again to stop.")
    }
}

#Preview {
    ZStack {
        Color.gray.opacity(0.15).ignoresSafeArea()
        InkyduCharacterView(mode: .tappable, isMouthOpen: false, size: 100)
    }
}
