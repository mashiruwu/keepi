import Foundation
import StoreKit
import Combine

/// Keepi Plus entitlement. Any of the product ids below unlocks Plus.
/// `premiumMonthly` is the original product; yearly and lifetime are new and
/// must exist in App Store Connect before they appear on the paywall.
@MainActor
class StoreKitPremiumManager: ObservableObject, PremiumAccessProviding {
    enum ProductID {
        static let monthly = "premiumMonthly"
        static let yearly = "keepiPlusYearly"
        static let lifetime = "keepiPlusLifetime"
        static let all = [yearly, monthly, lifetime]
    }

    @Published var hasPremium: Bool = false
    @Published var products: [Product] = []
    @Published var introEligibleIDs: Set<String> = []
    @Published var productLoadError: String?
    @Published var isLoadingProducts = false

    /// Kept for older call sites.
    var subscriptions: [Product] { products }

    private var updateListenerTask: Task<Void, Never>?

    init() {
        let args = MockData.launchArguments
        if args.contains("-mockData") && !args.contains("-mockFree") {
            hasPremium = true
            return
        }
        updateListenerTask = listenForTransactions()
        Task {
            await fetchProducts()
            await updateCustomerProductStatus()
        }
    }

    deinit {
        updateListenerTask?.cancel()
    }

    func canUse(_ feature: PremiumFeature) -> Bool {
        hasPremium
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if let transaction = try? self.checkVerified(result) {
                    await self.updateCustomerProductStatus()
                    await transaction.finish()
                }
            }
        }
    }

    func fetchProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        productLoadError = nil
        defer { isLoadingProducts = false }
        do {
            let loaded = try await Product.products(for: ProductID.all)
            products = loaded.sorted { order($0.id) < order($1.id) }
            var eligible = Set<String>()
            for product in loaded {
                if let subscription = product.subscription, subscription.introductoryOffer != nil,
                   await subscription.isEligibleForIntroOffer {
                    eligible.insert(product.id)
                }
            }
            introEligibleIDs = eligible
            if loaded.isEmpty {
                productLoadError = String(localized: "Keepi Plus isn't available right now.")
            }
        } catch {
            productLoadError = String(localized: "Keepi couldn't load Keepi Plus options.")
        }
    }

    private func order(_ id: String) -> Int {
        ProductID.all.firstIndex(of: id) ?? 99
    }

    func updateCustomerProductStatus() async {
        var isPremium = false
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result) else { continue }
            if ProductID.all.contains(transaction.productID), transaction.revocationDate == nil {
                isPremium = true
            }
        }
        hasPremium = isPremium
    }

    /// True after a purchase that waits for approval (Ask to Buy, SCA).
    private(set) var lastPurchaseWasPending = false

    func purchase(_ product: Product) async throws -> Bool {
        lastPurchaseWasPending = false
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await updateCustomerProductStatus()
            await transaction.finish()
            return true
        case .pending:
            lastPurchaseWasPending = true
            return false
        case .userCancelled:
            return false
        @unknown default:
            return false
        }
    }

    func restorePurchases() async throws -> Bool {
        try await AppStore.sync()
        await updateCustomerProductStatus()
        return hasPremium
    }

    private nonisolated func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified: throw StoreError.failedVerification
        case .verified(let safe): return safe
        }
    }
}

enum StoreError: Error {
    case failedVerification
}

// MARK: - Display helpers (pure, unit-tested)

enum PlanCopy {
    /// "1 week", "7 days", "1 month" for a subscription period.
    static func periodText(value: Int, unit: Product.SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: return value == 7 ? String(localized: "1 week") : (value == 1 ? String(localized: "1 day") : String(localized: "\(value) days"))
        case .week: return value == 1 ? String(localized: "1 week") : String(localized: "\(value) weeks")
        case .month: return value == 1 ? String(localized: "1 month") : String(localized: "\(value) months")
        case .year: return value == 1 ? String(localized: "1 year") : String(localized: "\(value) years")
        @unknown default: return String(localized: "\(value) days")
        }
    }

    /// Monthly equivalent of a yearly price, rounded down to cents.
    static func monthlyEquivalent(ofYearly price: Decimal) -> Decimal {
        var value = price / 12
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .down)
        return rounded
    }

    /// Percent saved by paying yearly instead of 12 × monthly.
    static func savingsPercent(yearly: Decimal, monthly: Decimal) -> Int? {
        let full = monthly * 12
        guard full > 0, yearly < full else { return nil }
        let pct = NSDecimalNumber(decimal: (full - yearly) / full * 100).doubleValue
        let rounded = Int(pct.rounded(.down))
        return rounded >= 5 ? rounded : nil
    }
}
