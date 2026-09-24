public struct TemplateLineID: Hashable, Codable, Sendable {
    public let key: TemplateKey
    public let index: Int

    init(key: TemplateKey, index: Int) {
        self.key = key
        self.index = index
    }
}
