import SwiftUI
import FirebaseCore

@main
struct KeepiApp: App {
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
        }
    }
}
