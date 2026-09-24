public struct TemplateLibrary: Sendable {
    public static let standard = TemplateLibrary()

    private let linesByKey: [TemplateKey: [ApprovedLine]]
    private let linesByID: [TemplateLineID: ApprovedLine]

    private init() {
        let content = Self.buildContent()

        var byKey: [TemplateKey: [ApprovedLine]] = [:]
        var byID: [TemplateLineID: ApprovedLine] = [:]

        for (key, variants) in content {
            var lines: [ApprovedLine] = []
            for (index, text) in variants.enumerated() {
                let id = TemplateLineID(key: key, index: index)
                let line = ApprovedLine(id: id, text: text)
                lines.append(line)
                byID[id] = line
            }
            byKey[key] = lines
        }

        linesByKey = byKey
        linesByID = byID
    }

    /// Every approved line in the library — the full membership set `OutputVerifier` checks
    /// against and `ExhaustiveSelectResponseTests`/`TemplateLibraryCoverageTests` audit.
    public var allLines: [ApprovedLine] {
        Array(linesByID.values)
    }

    func variants(for key: TemplateKey) -> [ApprovedLine] {
        linesByKey[key] ?? []
    }

    func hasContent(for key: TemplateKey) -> Bool {
        !(linesByKey[key] ?? []).isEmpty
    }

    func contains(_ id: TemplateLineID) -> Bool {
        linesByID[id] != nil
    }

    /// The guaranteed-populated safety-net key. If `select(for:rng:)` is ever asked for a
    /// key with no content (e.g. a future `MoveSelector` bug constructs a mismatched
    /// `(move, context)` pair), it falls back to this key rather than crashing —
    /// invariant 5: the story never stalls, never shows an error to the child. This key
    /// itself must always be populated; that is the one thing this type still asserts on,
    /// since a missing safety net is a build-time content bug, not a runtime classification
    /// edge case.
    static let fallbackKey = TemplateKey(move: .redirectMove, context: .slot(.genericRedirect))

    func select(for key: TemplateKey, rng: inout some RandomNumberGenerator) -> ApprovedLine {
        let options = variants(for: key)
        guard !options.isEmpty else {
            let fallbackOptions = variants(for: Self.fallbackKey)
            precondition(!fallbackOptions.isEmpty, "TemplateLibrary's own fallback key (\(Self.fallbackKey)) must always be populated")
            return fallbackOptions.randomElement(using: &rng)!
        }
        return options.randomElement(using: &rng)!
    }

    private static func buildContent() -> [TemplateKey: [String]] {
        var content: [TemplateKey: [String]] = [:]
        content.merge(rmContent()) { _, new in new }
        content.merge(clContent()) { _, new in new }
        content.merge(afContent()) { _, new in new }
        content.merge(rdContent()) { _, new in new }
        content.merge(cmVmPmContent()) { _, new in new }
        content.merge(sbContent()) { _, new in new }
        content.merge(seContent()) { _, new in new }
        content.merge(newStoryTopicsContent()) { _, new in new }
        return content
    }
}
