import UIKit
import PushToTalk

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Spin up the PushToTalk channel manager early so the app can be
        // resurrected by a PTT push even when launched from cold.
        Task { await PTTService.shared.start() }
        return true
    }
}
