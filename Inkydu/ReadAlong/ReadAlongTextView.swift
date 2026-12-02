import SwiftUI

/// Renders narration text with the word Sarah is currently speaking highlighted (warm
/// red, bold, ~10% larger), driven by real measured timing
/// (NarrationTimingLoader/WordTiming) compared against NarrationManager's actual
/// playback position — never a fake timer estimated from word count.
///
/// Shows only the CURRENT SENTENCE, not the whole page's narration
/// (final-ask-inkydu-flow #27) — a full paragraph card covered too much of the
/// illustration and didn't read as a lightweight caption. Sentences are derived from
/// the timing data itself (split after any word ending in `.`/`!`/`?`), so this stays
/// in sync with playback the same way full-paragraph highlighting did; only the
/// visible window changed.
///
/// Built via SwiftUI `Text` concatenation (`Text + Text`), not a row of separately
/// modified child views: `Text` supports per-run font/color/weight when concatenated
/// and reflows as one continuous paragraph, so the active word can change size without
/// the surrounding paragraph jumping to a new layout. A `.scaleEffect` on an individual
/// segment would not compose this way — scaling has to come from the segment's own font
/// size instead.
///
/// Falls back to plain, unhighlighted text if no timing data exists for this exact
/// line — always readable either way, never blocks on alignment data being present.
struct ReadAlongTextView: View {
    let text: String
    let timings: [WordTiming]?
    let currentPlaybackTime: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var baseFontSize: CGFloat = 18

    private var activeFontSize: CGFloat { baseFontSize * 1.1 }

    // Explicit dark ink, not .primary (final-ux-stabilization item #15): the card
    // background behind this text is a fixed cream/light color regardless of system
    // appearance, so .primary — which turns white in system Dark Mode — became
    // unreadable white-on-cream. The storybook page itself is meant to look the same
    // regardless of the device's Dark Mode setting. `static` (not instance `private
    // let`) so InkyduTests can assert on the exact color directly.
    static let inactiveWordColor = Color(red: 0.12, green: 0.1, blue: 0.08)
    static let activeWordColor = Color(red: 0.82, green: 0.16, blue: 0.16)
    private var inactiveWordColor: Color { Self.inactiveWordColor }
    private var activeWordColor: Color { Self.activeWordColor }

    private var activeWordIndex: Int? {
        guard let timings, !timings.isEmpty else { return nil }
        for (index, timing) in timings.enumerated() {
            if currentPlaybackTime >= timing.start && currentPlaybackTime < timing.end {
                return index
            }
        }
        return nil
    }

    // Sentence boundaries as index ranges into `timings` — split immediately after any
    // word ending in `.`, `!`, or `?`.
    private func sentenceRanges(for timings: [WordTiming]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var start = 0
        for (index, timing) in timings.enumerated() {
            let trimmed = timing.word.trimmingCharacters(in: .whitespaces)
            if trimmed.hasSuffix(".") || trimmed.hasSuffix("!") || trimmed.hasSuffix("?") {
                ranges.append(start..<(index + 1))
                start = index + 1
            }
        }
        if start < timings.count {
            ranges.append(start..<timings.count)
        }
        return ranges
    }

    // The sentence containing the active word, or — between words, e.g. a brief pause —
    // the most recently started sentence, so the caption doesn't blank out mid-pause.
    // Falls back to the first sentence before playback begins.
    private func currentSentenceRange(timings: [WordTiming]) -> Range<Int> {
        let ranges = sentenceRanges(for: timings)
        guard !ranges.isEmpty else { return 0..<timings.count }

        if let activeWordIndex, let match = ranges.first(where: { $0.contains(activeWordIndex) }) {
            return match
        }

        for range in ranges.reversed() {
            if let firstWord = timings[safe: range.lowerBound], currentPlaybackTime >= firstWord.start {
                return range
            }
        }
        return ranges[0]
    }

    // VoiceOver reads a stable sentence, rather than separate highlighted word runs
    // or the whole page each time focus reaches the current caption.
    var visibleSentenceText: String {
        guard let timings, !timings.isEmpty else { return text }
        return timings[currentSentenceRange(timings: timings)].map(\.word).joined(separator: " ")
    }

    var body: some View {
        Group {
            if let timings, !timings.isEmpty {
                let range = currentSentenceRange(timings: timings)
                assembledText(timings: Array(timings[range]), activeIndex: activeWordIndex.map { $0 - range.lowerBound })
            } else {
                Text(text)
                    .font(.system(size: baseFontSize))
                    .foregroundStyle(inactiveWordColor)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: activeWordIndex)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visibleSentenceText)
    }

    private func assembledText(timings: [WordTiming], activeIndex: Int?) -> Text {
        timings.enumerated().reduce(Text("")) { partial, element in
            let (index, timing) = element
            let isActive = index == activeIndex
            let segment = Text(timing.word + " ")
                .font(.system(size: isActive ? activeFontSize : baseFontSize, weight: isActive ? .bold : .regular))
                .foregroundColor(isActive ? activeWordColor : inactiveWordColor)
            return partial + segment
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
