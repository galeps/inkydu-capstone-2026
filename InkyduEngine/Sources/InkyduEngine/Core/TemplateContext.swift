/// P1-scoped stand-in for `docs/ARCHITECTURE.md`'s `(scene, beat)` template key component.
/// The full `SceneFSM` design keys templates by `(TeacherMoveID, scene, beat)`, but that FSM
/// is P2 scope and does not exist yet. `.slot`/`.topic` capture the real shape of today's
/// content (move-specific or story-topic-specific, not scene-numbered). P2 adds a `.scene`
/// case here additively — nothing that stores or switches over `TemplateContext` today
/// needs to change shape when that happens.
public enum TemplateContext: Hashable, Codable, Sendable {
    case slot(TemplateSlot)
    case topic(StoryTopic)
}
