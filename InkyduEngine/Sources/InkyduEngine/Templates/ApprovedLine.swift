/// Invariant 1's construction lockdown: `id`/`text` are public and readable by the app,
/// but the initializer has no access modifier (`internal`), so a plain `import InkyduEngine`
/// from outside this module cannot construct one. The only way to obtain an `ApprovedLine`
/// is to draw it from `TemplateLibrary`, which is exactly the guarantee invariant 1 needs:
/// no code path outside this module can synthesize a novel string and pass it off as approved.
public struct ApprovedLine: Equatable, Sendable {
    public let id: TemplateLineID
    public let text: String

    init(id: TemplateLineID, text: String) {
        self.id = id
        self.text = text
    }
}
