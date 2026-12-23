import SwiftUI

enum InsightsPeriod: CaseIterable {
    case week, month, all

    var title: LocalizedStringKey {
        switch self {
        case .week: return "7 days"
        case .month: return "This month"
        case .all: return "All time"
        }
    }

    func includes(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        switch self {
        case .week:
            guard let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) else { return true }
            return date >= start
        case .month:
            return calendar.isDate(date, equalTo: now, toGranularity: .month)
        case .all:
            return true
        }
    }
}

struct PremiumInsightsView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var interactor: HomeInteractor
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @ObservedObject private var draftManager = DraftManager.shared

    @State private var period: InsightsPeriod = .month
    @State private var showPaywall = false
    @State private var showWeekly = false

    private var isPlus: Bool { premiumManager.canUse(.emotionalAnalytics) }
    private var periodEntries: [TransactionModel] { interactor.listTransactions.filter { period.includes($0.date) } }
    private var expenses: [TransactionModel] { periodEntries.filter { $0.type == .expense } }
    private var reflected: [TransactionModel] { expenses.filter(\.reflectionCompleted) }
    private var total: Decimal { expenses.reduce(0) { $0 + $1.spendingAmount } }
    private var patterns: [SpendingPattern] { PatternEngine.patterns(for: periodEntries) { interactor.getEnvelopeNameById(id: $0) } }
    private var weekly: WeeklyReflection? {
        WeeklyReflectionEngine.generateReflection(for: interactor.listTransactions, unreviewedDraftsCount: draftManager.drafts.count, envelopes: interactor.listEnvelopes)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.l) {
                    KScreenHeader(title: "Insights", subtitle: "The story behind your spending")
                    KAdaptiveRow(spacing: KSpace.xs) {
                        ForEach(InsightsPeriod.allCases, id: \.self) { p in
                            KChip(title: p.title, isSelected: period == p) { period = p }
                        }
                    }
                    if interactor.isLoading && interactor.listTransactions.isEmpty {
                        KStateView(kind: .loading, title: "Opening your journal…")
                    } else if expenses.isEmpty {
                        KStateView(kind: .empty(.insightsLocked), title: "No spending in this period", message: "Log a few purchases and reflect on them — your patterns will show up here.")
                    } else {
                        summary
                        patternsSection
                        if weekly != nil { weeklyLink }
                        if isPlus {
                            feelingBreakdown
                            intentBreakdown
                            envelopeRegret
                        } else {
                            lockedCard
                        }
                    }
                }
                .padding(.horizontal, KSpace.screen)
                .padding(.top, KSpace.xs)
                .padding(.bottom, KSpace.section)
                .kReadableWidth()
            }
            .statusBarBacking()
            .kScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showWeekly) {
                if let weekly { WeeklyReflectionView(reflection: weekly) }
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    // MARK: Summary

    private var summary: some View {
        let progress = expenses.isEmpty ? 0 : Double(reflected.count) / Double(expenses.count)
        return VStack(alignment: .leading, spacing: KSpace.m) {
            KAdaptiveRow(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Spent").font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                    Text(KeepiFormat.currency(total)).font(KFont.amountHero).foregroundStyle(KColor.label).lineLimit(1).minimumScaleFactor(0.6)
                }
                if !typeSize.isAccessibilitySize { Spacer() }
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    Text("Worth it").font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                    Text(worthItShare).font(KFont.title3.monospacedDigit()).foregroundStyle(KColor.primary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                KProgressBar(value: progress)
                Text(String(localized: "\(reflected.count) of \(expenses.count) purchases reflected on"))
                    .font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
            }
        }
        .kCard(padding: KSpace.l)
        .accessibilityElement(children: .combine)
    }

    private var worthItShare: String {
        guard !reflected.isEmpty else { return "–" }
        let share = Double(reflected.filter { !$0.isRegretted }.count) / Double(reflected.count)
        return share.formatted(.percent.precision(.fractionLength(0)))
    }

    // MARK: Patterns

    @ViewBuilder private var patternsSection: some View {
        KSectionHeader(title: "Keepi noticed")
        if patterns.isEmpty {
            HStack(spacing: KSpace.s) {
                FrogMascot(mood: .thinking, animated: false).frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Patterns need a few more reflections").font(KFont.headline).foregroundStyle(KColor.label)
                    Text(String(localized: "\(min(reflected.count, PatternEngine.minimumEntries)) of \(PatternEngine.minimumEntries) reflections in this period"))
                        .font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    KProgressBar(value: Double(reflected.count) / Double(PatternEngine.minimumEntries))
                }
            }
            .kCard()
        } else {
            VStack(spacing: KSpace.xs) {
                ForEach(Array(patterns.enumerated()), id: \.element.id) { index, pattern in
                    if index == 0 || isPlus {
                        Group { if index == 0 { frogSays(pattern) } else { patternRow(pattern) } }
                            .kEntrance(delay: Double(index) * 0.04)
                    }
                }
                if !isPlus && patterns.count > 1 {
                    Button { showPaywall = true } label: {
                        HStack(spacing: KSpace.s) {
                            Image(systemName: "lock.fill").foregroundStyle(KColor.primary)
                                .frame(width: 36, height: 36).background(KColor.primarySoft, in: Circle())
                            Text(String(localized: "\(patterns.count - 1) more patterns with Keepi Plus"))
                                .font(KFont.bodyBold).foregroundStyle(KColor.label)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary)
                        }
                        .kCard()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// The strongest pattern comes from the frog itself.
    private func frogSays(_ p: SpendingPattern) -> some View {
        HStack(spacing: KSpace.xs) {
            FrogMascot(mood: .greeting).frame(width: 92, height: 92)
            Text(p.text).font(KFont.headline).foregroundStyle(KColor.label).fixedSize(horizontal: false, vertical: true)
                .padding(KSpace.m).padding(.leading, 10)
                .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
                .background(KTint.mint, in: SpeechBubble())
        }
        .accessibilityElement(children: .combine)
    }

    private func patternRow(_ p: SpendingPattern) -> some View {
        HStack(alignment: .top, spacing: KSpace.s) {
            Image(systemName: p.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(KColor.label.opacity(0.8))
                .frame(width: 40, height: 40)
                .background(KTint.forID(p.id), in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                .accessibilityHidden(true)
            Text(p.text).font(KFont.bodyBold).foregroundStyle(KColor.label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .kCard()
    }

    private var weeklyLink: some View {
        Button { if premiumManager.canUse(.weeklyReflection) { showWeekly = true } else { showPaywall = true } } label: {
            HStack(spacing: KSpace.s) {
                Image(systemName: "calendar.badge.clock").font(.system(size: 18, weight: .semibold)).foregroundStyle(KColor.label.opacity(0.8))
                    .frame(width: 40, height: 40).background(KTint.softButter, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last week in review").font(KFont.headline).foregroundStyle(KColor.label)
                    if !premiumManager.canUse(.weeklyReflection) {
                        Label("Keepi Plus", systemImage: "lock.fill").font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.primary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary)
            }
            .kCard()
        }
        .buttonStyle(.plain)
    }

    // MARK: Plus breakdowns

    private var feelingBreakdown: some View {
        let byFeeling = Dictionary(grouping: reflected, by: \.feelingKind)
        let maxAmount = byFeeling.values.map { $0.reduce(Decimal(0)) { $0 + $1.spendingAmount } }.max() ?? 1
        return VStack(alignment: .leading, spacing: KSpace.s) {
            KSectionHeader(title: "Spending by feeling")
            VStack(spacing: KSpace.s) {
                ForEach(FeelingKind.allCases.reversed()) { kind in
                    let items = byFeeling[kind] ?? []
                    let amount = items.reduce(Decimal(0)) { $0 + $1.spendingAmount }
                    HStack(spacing: KSpace.s) {
                        FeelingFace(kind: kind).frame(width: 28, height: 28)
                        GeometryReader { geo in
                            Capsule().fill(kind.color)
                                .frame(width: max(6, geo.size.width * ratio(amount, maxAmount)))
                                .frame(maxHeight: .infinity, alignment: .center)
                        }
                        .frame(height: 12)
                        Text(KeepiFormat.currency(amount)).font(KFont.footnote.monospacedDigit().weight(.semibold)).foregroundStyle(KColor.labelSecondary)
                            .frame(minWidth: 72, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(localized: "\(kind.name): \(KeepiFormat.currency(amount)), \(items.count) purchases"))
                }
            }
            .kCard()
        }
    }

    private var intentBreakdown: some View {
        VStack(alignment: .leading, spacing: KSpace.s) {
            KSectionHeader(title: "Planned vs impulsive")
            HStack(spacing: KSpace.xs) {
                intentTile(.planned, title: "Planned", symbol: "checkmark.circle.fill")
                intentTile(.impulsive, title: "Impulsive", symbol: "bolt.fill")
            }
        }
    }

    private func intentTile(_ intent: SpendingIntent, title: LocalizedStringKey, symbol: String) -> some View {
        let items = expenses.filter { $0.spendingIntent == intent }
        let amount = items.reduce(Decimal(0)) { $0 + $1.spendingAmount }
        let judged = items.filter { $0.reflectionCompleted }
        let regret = judged.isEmpty ? nil : Double(judged.filter(\.isRegretted).count) / Double(judged.count)
        return VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol).font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
            Text(KeepiFormat.currency(amount)).font(KFont.title3.monospacedDigit()).foregroundStyle(KColor.label).lineLimit(1).minimumScaleFactor(0.7)
            Text(String(localized: "\(items.count) purchases")).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
            if let regret {
                Text(String(localized: "\(regret.formatted(.percent.precision(.fractionLength(0)))) regretted"))
                    .font(KFont.footnote.weight(.semibold)).foregroundStyle(regret > 0.4 ? KColor.warning : KColor.primary)
            }
        }
        .kCard()
        .accessibilityElement(children: .combine)
    }

    private var envelopeRegret: some View {
        let groups = Self.regretGroups(reflected)
        return VStack(alignment: .leading, spacing: KSpace.s) {
            KSectionHeader(title: "Regret by envelope")
            VStack(spacing: KSpace.s) {
                ForEach(groups) { g in
                    let share = g.share
                    HStack(spacing: KSpace.s) {
                        EnvelopeBadge(icon: interactor.listEnvelopes.first { $0.id == g.id }?.icon ?? "", id: g.id, size: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(interactor.getEnvelopeNameById(id: g.id)).font(KFont.subheadlineBold).foregroundStyle(KColor.label)
                                Spacer()
                                Text(share.formatted(.percent.precision(.fractionLength(0)))).font(KFont.footnote.monospacedDigit().weight(.semibold)).foregroundStyle(KColor.labelSecondary)
                            }
                            KProgressBar(value: share, tint: share > 0.4 ? KColor.warning : KColor.primary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .kCard()
        }
    }

    private var lockedCard: some View {
        VStack(spacing: KSpace.s) {
            SceneArtwork(scene: .insightsLocked, height: 130)
            Text("See what drives your spending").font(KFont.headline).foregroundStyle(KColor.label)
            Text("Feelings, impulses and envelopes side by side — and which purchases you'd skip next time.")
                .font(KFont.subheadline).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
            Button("Unlock with Keepi Plus") { showPaywall = true }.buttonStyle(.kPrimary).padding(.top, KSpace.xs)
        }
        .kCard(padding: KSpace.l)
    }

    struct RegretGroup: Identifiable {
        let id: String
        let total: Int
        let regret: Int
        var share: Double { total > 0 ? Double(regret) / Double(total) : 0 }
    }

    /// Envelopes ranked by the share of reflected purchases that were regretted (top 5).
    static func regretGroups(_ items: [TransactionModel]) -> [RegretGroup] {
        let byEnvelope: [String: [TransactionModel]] = Dictionary(grouping: items, by: { $0.envelopeId })
        var groups: [RegretGroup] = []
        for (id, list) in byEnvelope where !list.isEmpty {
            let regret = list.filter { $0.isRegretted }.count
            groups.append(RegretGroup(id: id, total: list.count, regret: regret))
        }
        groups.sort { $0.share > $1.share }
        return Array(groups.prefix(5))
    }

    private func ratio(_ a: Decimal, _ b: Decimal) -> CGFloat {
        guard b > 0 else { return 0 }
        return CGFloat(NSDecimalNumber(decimal: a / b).doubleValue)
    }
}
