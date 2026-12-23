import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var store: StoreKitPremiumManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var selectedID: String?
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var errorMessage: LocalizedStringKey?

    private let privacyURL = URL(string: "https://github.com/mashiruwu/keepi/blob/main/PRIVACY.md")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    private var selected: Product? {
        store.products.first { $0.id == selectedID } ?? store.products.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: KSpace.l) {
                    hero
                    plans
                    if typeSize.isAccessibilitySize { finePrint } // leaves the bar with only the button
                    benefits
                    if let errorMessage {
                        Text(errorMessage).font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.error).multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, KSpace.screen)
                .padding(.bottom, KSpace.l)
                .kReadableWidth()
            }
            .kScreenBackground()
            .safeAreaInset(edge: .bottom) { purchaseBar }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                        .font(KFont.bodyBold)
                        .foregroundStyle(KColor.labelSecondary)
                }
            }
        }
        .tint(KColor.primary)
        .onChange(of: store.hasPremium) { if $0 { dismiss() } }
        .task {
            if store.products.isEmpty { await store.fetchProducts() }
            if selectedID == nil { selectedID = store.products.first?.id }
        }
        .onChange(of: store.products.map(\.id)) { ids in
            if selectedID == nil || !ids.contains(selectedID ?? "") { selectedID = ids.first }
        }
    }

    // MARK: Sections

    private var hero: some View {
        VStack(spacing: KSpace.s) {
            ZStack {
                Circle().fill(KTint.mint).frame(width: 96, height: 96)
                FrogMascot(mood: .celebrating).frame(width: 96, height: 96)
            }
            Text("KEEPI PLUS").font(KFont.caption).tracking(1.6).foregroundStyle(KColor.primary)
            Text("Understand why you spend").font(KFont.title).foregroundStyle(KColor.label).multilineTextAlignment(.center)
            Text("Logging, envelopes, reflections and streaks stay free. Plus turns your journal into patterns you can act on.")
                .font(KFont.callout).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, KSpace.xs)
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: KSpace.m) {
            benefit("chart.bar.xaxis", "Every insight", "Feelings, impulses and envelopes — see which purchases you regret and why.")
            benefit("calendar.badge.clock", "Weekly review", "A calm summary of your week with what stood out.")
            benefit("arrow.down.doc.fill", "Import statements", "Bring in a CSV from your bank and reflect at your pace.")
            benefit("wand.and.stars", "Smart envelopes", "Keepi learns where recurring purchases belong.")
        }
        .kCard(padding: KSpace.l)
    }

    private func benefit(_ icon: String, _ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: KSpace.s) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(KColor.primary)
                .frame(width: 40, height: 40)
                .background(KColor.primarySoft, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(KFont.headline).foregroundStyle(KColor.label)
                Text(text).font(KFont.footnote).foregroundStyle(KColor.labelSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var plans: some View {
        if store.products.isEmpty {
            if let error = store.productLoadError {
                KStateView(kind: .error, title: LocalizedStringKey(error), message: "Check your connection and try again.", actionTitle: "Try again") {
                    Task { await store.fetchProducts() }
                }
            } else {
                KStateView(kind: .loading, title: "Loading plans…")
            }
        } else {
            VStack(spacing: KSpace.xs) {
                ForEach(store.products, id: \.id) { product in
                    planRow(product)
                }
            }
        }
    }

    private func planRow(_ product: Product) -> some View {
        let isSelected = product.id == selected?.id
        return Button {
            KHaptics.tap()
            selectedID = product.id
        } label: {
            HStack(spacing: KSpace.s) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isSelected ? KColor.primary : KColor.fillStrong)
                VStack(alignment: .leading, spacing: 2) {
                    KAdaptiveRow(spacing: KSpace.xs) {
                        Text(planTitle(product)).font(KFont.headline).foregroundStyle(KColor.label)
                        if let badge = badge(product) {
                            Text(badge).font(KFont.caption).foregroundStyle(KColor.onPrimary)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(KColor.primary, in: Capsule())
                        }
                    }
                    if typeSize.isAccessibilitySize { price(product) }
                    Text(planDetail(product)).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: KSpace.xs)
                if !typeSize.isAccessibilitySize { price(product) }
            }
            .padding(KSpace.m)
            .background(KColor.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(isSelected ? KColor.primary : KColor.separator, lineWidth: isSelected ? KBorder.selected : KBorder.regular))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var purchaseBar: some View {
        VStack(spacing: KSpace.xs) {
            if let product = selected {
                Button { purchase(product) } label: {
                    HStack { if isPurchasing { ProgressView().tint(KColor.onPrimary) }; Text(ctaTitle(product)) }
                }
                .buttonStyle(.kPrimary)
                .disabled(isPurchasing || isRestoring)
            }
            if !typeSize.isAccessibilitySize { finePrint }
        }
        .padding(.horizontal, KSpace.screen)
        .padding(.top, KSpace.s)
        .background(KColor.background)
        .kReadableWidth()
    }

    private func price(_ product: Product) -> some View {
        Text(product.displayPrice).font(KFont.headline.monospacedDigit()).foregroundStyle(KColor.label)
    }

    private var finePrint: some View {
        VStack(spacing: KSpace.xs) {
            if let product = selected {
                Text(disclosure(product))
                    .font(KFont.footnote).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            KAdaptiveRow(spacing: KSpace.m) {
                Button(isRestoring ? "Restoring…" : "Restore purchases") { restore() }
                    .disabled(isPurchasing || isRestoring)
                Link("Terms", destination: termsURL)
                Link("Privacy", destination: privacyURL)
            }
            .font(KFont.footnote.weight(.semibold))
            .foregroundStyle(KColor.primary)
            .frame(minHeight: KSpace.minTap)
        }
    }

    // MARK: Copy

    private func isLifetime(_ p: Product) -> Bool { p.type == .nonConsumable }
    private func freeTrial(_ p: Product) -> Product.SubscriptionOffer? {
        guard store.introEligibleIDs.contains(p.id), let offer = p.subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        return offer
    }

    private func planTitle(_ p: Product) -> LocalizedStringKey {
        if isLifetime(p) { return "Lifetime" }
        switch p.subscription?.subscriptionPeriod.unit {
        case .year: return "Yearly"
        case .month: return "Monthly"
        case .week: return "Weekly"
        default: return LocalizedStringKey(p.displayName)
        }
    }

    private func planDetail(_ p: Product) -> String {
        if isLifetime(p) { return String(localized: "Pay once, keep Plus forever") }
        var parts: [String] = []
        if let trial = freeTrial(p) {
            parts.append(String(localized: "\(PlanCopy.periodText(value: trial.period.value, unit: trial.period.unit)) free"))
        }
        if p.subscription?.subscriptionPeriod.unit == .year {
            let monthly = PlanCopy.monthlyEquivalent(ofYearly: p.price)
            parts.append(String(localized: "\(monthly.formatted(p.priceFormatStyle))/month, billed yearly"))
        } else {
            parts.append(String(localized: "Billed monthly, cancel anytime"))
        }
        return parts.joined(separator: " · ")
    }

    private func badge(_ p: Product) -> LocalizedStringKey? {
        guard p.subscription?.subscriptionPeriod.unit == .year else { return nil }
        if let monthly = store.products.first(where: { $0.subscription?.subscriptionPeriod.unit == .month }),
           let pct = PlanCopy.savingsPercent(yearly: p.price, monthly: monthly.price) {
            return LocalizedStringKey(String(localized: "Save \(pct)%"))
        }
        return "Best value"
    }

    private func ctaTitle(_ p: Product) -> LocalizedStringKey {
        if isPurchasing { return "Processing…" }
        if let trial = freeTrial(p) {
            return LocalizedStringKey(String(localized: "Start \(PlanCopy.periodText(value: trial.period.value, unit: trial.period.unit)) free trial"))
        }
        if isLifetime(p) { return LocalizedStringKey(String(localized: "Buy for \(p.displayPrice)")) }
        return "Continue"
    }

    private func disclosure(_ p: Product) -> String {
        if isLifetime(p) { return String(localized: "One-time purchase. No subscription.") }
        let period = p.subscription?.subscriptionPeriod.unit == .year ? String(localized: "year") : String(localized: "month")
        if let trial = freeTrial(p) {
            return String(localized: "Free for \(PlanCopy.periodText(value: trial.period.value, unit: trial.period.unit)), then \(p.displayPrice)/\(period). Renews automatically until cancelled at least 24 hours before the trial ends. Manage in Settings › Apple ID › Subscriptions.")
        }
        return String(localized: "\(p.displayPrice)/\(period). Renews automatically until cancelled at least 24 hours before the period ends. Manage in Settings › Apple ID › Subscriptions.")
    }

    // MARK: Actions

    private func purchase(_ product: Product) {
        isPurchasing = true
        errorMessage = nil
        Task {
            do {
                let success = try await store.purchase(product)
                isPurchasing = false
                if success { KHaptics.success(); dismiss() }
                else if store.lastPurchaseWasPending { errorMessage = "Purchase pending approval. Keepi Plus unlocks as soon as it's approved." }
            } catch {
                isPurchasing = false
                // A verification failure can follow a real charge, so don't promise "not charged".
                errorMessage = "The purchase couldn't be completed. Please try again or restore purchases."
            }
        }
    }

    private func restore() {
        isRestoring = true
        errorMessage = nil
        Task {
            do {
                let restored = try await store.restorePurchases()
                isRestoring = false
                if restored { dismiss() } else { errorMessage = "No Keepi Plus purchase was found for this Apple ID." }
            } catch {
                isRestoring = false
                errorMessage = "Keepi couldn't restore purchases. Please try again."
            }
        }
    }
}
