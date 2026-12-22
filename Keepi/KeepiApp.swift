import SwiftUI
import FirebaseCore
import UserNotifications

/// Opens the deep link a tapped notification carries (the daily reminder opens "Add").
final class NotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["deeplink"] as? String,
              let url = URL(string: link), url.scheme == "keepi" else { return }
        await MainActor.run { UIApplication.shared.open(url) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@main
struct KeepiApp: App {
    @UIApplicationDelegateAdaptor(NotificationDelegate.self) private var notificationDelegate
    @StateObject private var premiumManager = StoreKitPremiumManager()

    init() {
        FirebaseApp.configure()
        if ReminderManager.shared.isEnabled { ReminderManager.shared.reschedule() }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(premiumManager)
                .tint(KColor.primary)
                // Short screens stay still; only content that doesn't fit scrolls.
                .scrollBounceBehavior(.basedOnSize)
        }
    }
}
