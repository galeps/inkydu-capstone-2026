import Foundation

/// Ported verbatim from `AITeacherService.normalize`. Public — this is a pure text utility,
/// not safety-sensitive, and the app adapter needs it to replicate a couple of
/// original-code special cases (`"why"`/page-12-favorite-part priority) that were never
/// part of the classifier's own topic matching. See `TopicMatcher`'s doc comment.
public enum TextNormalizer {
    public static func normalize(_ text: String) -> String {
        text
            .lowercased()
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
