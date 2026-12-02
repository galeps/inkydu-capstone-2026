import Combine
import Foundation
import Network

/// Real internet reachability via NWPathMonitor — not inferred from a failed request.
/// Fixed narration, read-along, fallback choices, and local story logic all keep working
/// offline; only the live ElevenLabs conversation (scheduled-listening capture and Ask
/// Inkydu) actually needs this.
@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isOnline = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.inkydu.app.NetworkMonitor")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.isOnline = online
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
