import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @AppStorage("notFirstTime") private var notFirstTime = false
    @AppStorage("hasSeenOnboardingPaywall") private var hasSeenOnboardingPaywall = false
    @State private var showOnboardingPaywall = false

    private var args: [String] { MockData.launchArguments }

    var body: some View {
        Group {
            if args.contains("-onboarding") || (!notFirstTime && !args.contains("-mockData")) {
                OnboardingTabView(notFirstTime: $notFirstTime)
                    .transition(.opacity)
            } else if args.contains("-paywall") {
                PaywallView()
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(KMotion.standard, value: notFirstTime)
        .onChange(of: notFirstTime) { completedOnboarding in
            guard completedOnboarding, !hasSeenOnboardingPaywall else { return }
            hasSeenOnboardingPaywall = true
            if !premiumManager.hasPremium {
                // Let the app appear first, then offer Plus once. Always dismissible.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showOnboardingPaywall = true }
            }
        }
        .sheet(isPresented: $showOnboardingPaywall) {
            PaywallView()
        }
    }
}
