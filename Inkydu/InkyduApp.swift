import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = .portrait

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        Self.orientationLock
    }
}

enum AppOrientation {
    case portrait
    case landscape

    var mask: UIInterfaceOrientationMask {
        switch self {
        case .portrait:
            return .portrait
        case .landscape:
            // Both landscape directions — the child/teacher can hold the device either
            // way; only .landscapeLeft was previously allowed, an unnecessary restriction.
            return .landscape
        }
    }
}

enum OrientationLock {
    static func set(_ orientation: AppOrientation) {
        AppDelegate.orientationLock = orientation.mask

        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            return
        }

        let preferences = UIWindowScene.GeometryPreferences.iOS(
            interfaceOrientations: orientation.mask
        )

        windowScene.windows.forEach {
            $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        windowScene.requestGeometryUpdate(preferences) { error in
            print("Orientation update failed: \(error.localizedDescription)")
        }
    }
}

@main
struct InkyduApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            if NSClassFromString("XCTestCase") != nil {
                // Hosted unit tests construct their own injected view models.
                // Never initialize the production LiveKit/audio stack behind them.
                Color.clear
            } else {
                ContentView()
            }
        }
    }
}
