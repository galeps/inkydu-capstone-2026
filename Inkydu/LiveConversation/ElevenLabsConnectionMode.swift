/// How the app authenticates its ElevenLabs conversation connection.
///
/// PUBLIC_AGENT_MODE = demo (current, active mode): connects directly with just an
/// agent ID (`InkyduDemoConfiguration.elevenLabsAgentID`) — no backend, no signed URL,
/// no locally-running server required. Safe only because the agent has `enable_auth:
/// false` (verified live, see `InkyduDemoConfiguration`), not because agent IDs are
/// hidden.
///
/// PRIVATE_AGENT_MODE = future production recommendation: once a real deployment
/// exists and the agent should require authentication, flip `enable_auth: true` on the
/// agent and switch this to `.privateSignedURL`, which routes through
/// `InkyduBackendClient`/`backend/` (already built, just not the active path for this
/// demo build). The permanent `ELEVENLABS_API_KEY` must never move to the client
/// either way — it stays server-side.
enum ElevenLabsConnectionMode: Equatable {
    case publicAgent(agentID: String)
    case privateSignedURL

    static let current: ElevenLabsConnectionMode = .publicAgent(
        agentID: InkyduDemoConfiguration.elevenLabsAgentID
    )
}
