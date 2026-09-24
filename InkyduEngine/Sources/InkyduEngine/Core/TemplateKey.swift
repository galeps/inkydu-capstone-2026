public struct TemplateKey: Hashable, Codable, Sendable {
    public let move: TeacherMoveID
    public let context: TemplateContext

    public init(move: TeacherMoveID, context: TemplateContext) {
        self.move = move
        self.context = context
    }
}
