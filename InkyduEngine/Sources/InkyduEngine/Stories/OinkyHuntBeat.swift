/// Finite interpretation of hunt responses; no spoken text is generated here.
public enum OinkyHuntBeat {
    public enum Response: Equatable, Sendable { case found, notFound, unrelated }

    public static func classify(_ transcript: String) -> Response {
        let text = TextNormalizer.normalize(transcript)
        if ["can t", "don t", "didn t"].contains(where: text.contains) { return .notFound }
        if ["not", "cant", "can't", "cannot", "where", "no", "dont", "don't"].contains(where: {
            text.split(separator: " ").contains(Substring($0))
        }) { return .notFound }
        let words = Set(text.split(separator: " "))
        if ["found", "oinky", "pig"].contains(where: { words.contains(Substring($0)) })
            || ["there he is", "see him", "see oinky"].contains(where: text.contains) {
            return .found
        }
        return .unrelated
    }
}
