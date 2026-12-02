/// Stand-in for `docs/ARCHITECTURE.md`'s `(scene, beat)` template key component.
/// `SceneFSM` now exists, but it owns scene progression only. It does not key templates.
/// Scene-grounded lines are addressed through story-pack comment beats, which map to
/// named `.slot` cases (for example `bunnyfieldCover`); `.topic` covers story-topic
/// redirects. A `.scene` case can still be added here additively if templates ever need
/// to be keyed by scene number — nothing that stores or switches over `TemplateContext`
/// today would need to change shape.
public enum TemplateContext: Hashable, Codable, Sendable {
    case slot(TemplateSlot)
    case topic(StoryTopic)
}
