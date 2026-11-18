/// Release builds always require a provisioned private connection. Missing or
/// revoked credentials follow the existing local narration fallback.
enum ElevenLabsConnectionMode: Equatable {
    case publicAgent(agentID: String)
    case privateSignedURL

    static var current: ElevenLabsConnectionMode {
        #if DEBUG
        // Keep the existing public-agent development demo available, while enrolled
        // development installations exercise the same private path as release.
        if BackendCredentialStore.read() == nil {
            return .publicAgent(agentID: InkyduDemoConfiguration.elevenLabsAgentID)
        }
        #endif
        return .privateSignedURL
    }
}
