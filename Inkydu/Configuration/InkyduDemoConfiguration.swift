/// Non-secret runtime configuration for the current public-demo build. An Agent ID is
/// not a secret — it identifies which Agent to talk to, the same way a phone number
/// identifies who to call, not a password. It is safe to ship inside the compiled app.
///
/// This is the SAME agent already used and documented in
/// docs/ELEVENLABS_AGENT_CONFIG.md — verified live (2026-08-08) to already have
/// `enable_auth: false`, meaning it accepts direct WebSocket connections using only its
/// agent ID, no signed URL, no API key (confirmed with a real handshake against
/// `wss://api.elevenlabs.io/v1/convai/conversation?agent_id=...`, not assumed from the
/// task prompt). A separate "Inkydu Demo" agent was deliberately NOT created: there is
/// no separately deployed "production" environment yet that sharing this agent could
/// put at risk, and maintaining two agents in sync would be pure overhead. Reconsider
/// this once a real production deployment exists — see
/// docs/ELEVENLABS_AGENT_CONFIG.md's "future production" note.
enum InkyduDemoConfiguration {
    static let elevenLabsAgentID = "agent_7401kzg76kqzerxtye368ndspaw9"
}
