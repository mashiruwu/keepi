import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @ObservedObject private var draftManager = DraftManager.shared
    @ObservedObject private var habits = HabitStore.shared
    @AppStorage("didDismissCSVImportDiscovery") private var didDismissImportCard = false

    @Binding var selectedTab: MainTab
    let addEntryRequest: UUID

    @State private var showNewEntry = false
    @State private var editingEntry: TransactionModel?
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showWeekly = false
    @State private var toast: LocalizedStringKey?
    @State private var spentShown: Double = 0

    private var todayEntries: [TransactionModel] {
        interactor.listTransactions.filter { Calendar.current.isDateInToday($0.date) }.sorted { $0.date > $1.date }
    }
    private var spentToday: Decimal { todayEntries.reduce(0) { $0 + $1.spendingAmount } }
    private var entryDates: [Date] { HabitEngine.activityDates(interactor.listTransactions) }
    private var streak: Int { HabitEngine.currentStreak(entryDates: entryDates, noSpendDays: habits.noSpendDays) }
    private var week: [Bool] { HabitEngine.lastSevenDays(entryDates: entryDates, noSpendDays: habits.noSpendDays) }
    private var pendingCount: Int {
        interactor.listTransactions.filter { $0.type == .expense && !$0.reflectionCompleted }.count + draftManager.drafts.count
    }
    private var lookBack: TransactionModel? {
        HabitEngine.lookBackCandidates(interactor.listTransactions, skipped: habits.skippedLookBacks).first
    }
    private var weekly: WeeklyReflection? {
        WeeklyReflectionEngine.generateReflection(for: interactor.listTransactions, unreviewedDraftsCount: draftManager.drafts.count, envelopes: interactor.listEnvelopes)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.l) {
                    KScreenHeader(title: "Today", subtitle: LocalizedStringKey(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))) {
                        KIconButton(systemName: "gearshape.fill", label: "Settings", tint: KColor.labelSecondary) { showSettings = true }
                    }
                    hero
                    if pendingCount > 0 { pendingCard.kEntrance() }
                    if let lookBack { LookBackCard(entry: lookBack, envelopeName: interactor.getEnvelopeNameById(id: lookBack.envelopeId)).kEntrance(delay: 0.04) }
                    if weekly != nil { weeklyCard.kEntrance(delay: 0.08) }
                    if interactor.listTransactions.count < 5 && !didDismissImportCard && !interactor.isLoading { importCard }
                    entriesSection
                }
                .padding(.horizontal, KSpace.screen)
                .padding(.top, KSpace.xs)
                .padding(.bottom, KSpace.section)
                .kReadableWidth()
            }
            .refreshable { interactor.loadData() }
            .statusBarBacking()
            .kScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .bottom) { toastView }
            .navigationDestination(isPresented: $showWeekly) {
                if let weekly { WeeklyReflectionView(reflection: weekly) }
            }
        }
        .sheet(isPresented: $showNewEntry) {
            EntryEditorView(onSaved: entrySaved).environmentObject(interactor)
        }
        .sheet(item: $editingEntry) { entry in
            EntryEditorView(existing: entry).environmentObject(interactor)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(interactor)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onChange(of: addEntryRequest) { _ in showNewEntry = true }
        .onAppear { animateSpent() }
        .onChange(of: spentToday) { _ in animateSpent() }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: KSpace.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Spent today").font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                    CountUpText(value: spentShown) { KeepiFormat.currency(Decimal($0)) }
                        .font(KFont.amountHero)
                        .foregroundStyle(KColor.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityLabel(KeepiFormat.currency(spentToday))
                    Text(entriesCountText).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                }
                Spacer(minLength: KSpace.xs)
                VStack(spacing: 2) {
                    StreakFlame(lit: streak > 0).frame(width: 30, height: 38)
                    Text("\(streak)").font(KFont.title3).foregroundStyle(KColor.label).monospacedDigit()
                    Text(streak == 1 ? "day" : "days").font(KFont.caption).foregroundStyle(KColor.labelSecondary)
                }
                .padding(.horizontal, KSpace.s)
                .padding(.vertical, KSpace.xs)
                .background(KColor.surfaceSecondary, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Streak: \(streak) days"))
            }

            VStack(alignment: .leading, spacing: KSpace.xs) {
                PondTrail(days: week)
                Text(streakMessage).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button { showNewEntry = true } label: {
                Label("Log a purchase", systemImage: "plus")
            }
            .buttonStyle(.kPrimary)

            if todayEntries.isEmpty {
                Button {
                    KHaptics.tap()
                    let wasOn = habits.isNoSpend()
                    habits.toggleNoSpend()
                    if !wasOn { showToast("No-spend day saved. Nice!") }
                } label: {
                    Label(habits.isNoSpend() ? "No-spend day ✓" : "Mark a no-spend day", systemImage: habits.isNoSpend() ? "checkmark.circle.fill" : "leaf")
                }
                .buttonStyle(.kSecondary)
                .accessibilityHint("Keeps your streak on days you didn't spend")
            }
        }
        .kCard(padding: KSpace.l)
    }

    private var entriesCountText: String {
        todayEntries.count == 1 ? String(localized: "1 entry") : String(localized: "\(todayEntries.count) entries")
    }

    private var streakMessage: LocalizedStringKey {
        if habits.isNoSpend() { return "A no-spend day counts. Enjoy it." }
        if !todayEntries.isEmpty { return streak > 1 ? "You showed up today. Keep the trail going." : "Nice start — come back tomorrow to build a streak." }
        if streak > 0 { return "Log today or mark a no-spend day to keep your trail." }
        return "Log a purchase or mark a no-spend day to start a trail."
    }

    // MARK: Cards

    private var pendingCard: some View {
        Button { selectedTab = .reflect } label: {
            HStack(spacing: KSpace.s) {
                FrogMascot(mood: .thinking, animated: false)
                    .padding(4)
                    .frame(width: 56, height: 56)
                    .background(KTint.lavender, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(pendingCount == 1 ? String(localized: "1 purchase to reflect on") : String(localized: "\(pendingCount) purchases to reflect on"))
                        .font(KFont.headline).foregroundStyle(KColor.label)
                    Text("How did they feel? Takes a few seconds each.").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary).accessibilityHidden(true)
            }
            .kCard()
        }
        .buttonStyle(.plain)
    }

    private var weeklyCard: some View {
        Button {
            if premiumManager.canUse(.weeklyReflection) { showWeekly = true } else { showPaywall = true }
        } label: {
            HStack(spacing: KSpace.s) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(KColor.label.opacity(0.8))
                    .frame(width: 48, height: 48)
                    .background(KTint.softButter, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your week in review is ready").font(KFont.headline).foregroundStyle(KColor.label)
                    if premiumManager.canUse(.weeklyReflection) {
                        Text("See what stood out last week").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    } else {
                        Label("Keepi Plus", systemImage: "lock.fill").font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.primary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary).accessibilityHidden(true)
            }
            .kCard()
        }
        .buttonStyle(.plain)
    }

    private var importCard: some View {
        HStack(alignment: .top, spacing: KSpace.s) {
            CSVImportLauncherButton {
                HStack(spacing: KSpace.s) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(KColor.label.opacity(0.8))
                        .frame(width: 48, height: 48)
                        .background(KTint.mint, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bring in past spending").font(KFont.headline).foregroundStyle(KColor.label)
                        Text("Import a CSV from your bank, then reflect at your own pace.").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                KMotion.perform { didDismissImportCard = true }
            } label: {
                Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(KColor.labelTertiary)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss import suggestion")
        }
        .kCard()
    }

    // MARK: Entries

    @ViewBuilder private var entriesSection: some View {
        KSectionHeader(title: "Today's entries")
        if interactor.isLoading && interactor.listTransactions.isEmpty {
            KStateView(kind: .loading, title: "Opening your journal…")
        } else if interactor.loadFailed && interactor.listTransactions.isEmpty {
            KStateView(kind: .error, title: "Couldn't load your journal", message: "Check your connection and try again.", actionTitle: "Try again") {
                interactor.loadData()
            }
        } else if todayEntries.isEmpty {
            KStateView(kind: .empty(.emptyJournal), title: "Nothing logged today", message: "Every entry is a tiny note to future you.", actionTitle: "Log a purchase") {
                showNewEntry = true
            }
        } else {
            LazyVStack(spacing: KSpace.xs) {
                ForEach(Array(todayEntries.enumerated()), id: \.element.id) { index, entry in
                    Button { editingEntry = entry } label: {
                        EntryRow(entry: entry, envelopeName: interactor.getEnvelopeNameById(id: entry.envelopeId))
                    }
                    .buttonStyle(.plain)
                    .kEntrance(delay: min(Double(index) * 0.03, 0.2))
                }
            }
        }
    }

    // MARK: Toast

    @ViewBuilder private var toastView: some View {
        if let toast {
            HStack(spacing: KSpace.xs) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(KColor.success)
                Text(toast).font(KFont.subheadlineBold).foregroundStyle(KColor.label)
            }
            .padding(.horizontal, KSpace.m)
            .padding(.vertical, KSpace.s)
            .background(KColor.surface, in: Capsule())
            .kElevation()
            .padding(.bottom, KSpace.m)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .allowsHitTesting(false)
            .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func showToast(_ text: LocalizedStringKey) {
        KMotion.perform(KMotion.spring) { toast = text }
        UIAccessibility.post(notification: .announcement, argument: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            KMotion.perform { toast = nil }
        }
    }

    private func entrySaved(_ entry: TransactionModel) {
        if entry.type == .expense, Calendar.current.isDateInToday(entry.date), habits.isNoSpend() { habits.toggleNoSpend() }
        let newStreak = HabitEngine.currentStreak(entryDates: HabitEngine.activityDates(interactor.listTransactions + [entry]), noSpendDays: habits.noSpendDays)
        if entry.type == .expense && !entry.reflectionCompleted {
            showToast("Saved — it's waiting in Reflect")
        } else if newStreak > 1 {
            showToast(LocalizedStringKey(String(localized: "Saved · \(newStreak)-day streak")))
        } else {
            showToast("Saved")
        }
    }

    private func animateSpent() {
        let target = NSDecimalNumber(decimal: spentToday).doubleValue
        if KMotion.reduceMotion { spentShown = target; return }
        withAnimation(.easeOut(duration: 0.75)) { spentShown = target }
    }
}

/// "Still worth it?" — re-rate a purchase from a few days ago.
struct LookBackCard: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @ObservedObject var entry: TransactionModel
    let envelopeName: String
    @State private var answered: Bool?

    private var daysAgo: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: entry.date), to: Calendar.current.startOfDay(for: Date())).day ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KSpace.s) {
            HStack(spacing: KSpace.xs) {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(KColor.primary)
                Text("Look back").font(KFont.caption).textCase(.uppercase).foregroundStyle(KColor.primary)
                Spacer()
                Button { HabitStore.shared.skipLookBack(id: entry.id) } label: {
                    Text("Skip").font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                        .frame(minWidth: KSpace.minTap, minHeight: KSpace.minTap, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip this look back")
            }
            .padding(.vertical, -KSpace.xs)
            HStack(spacing: KSpace.s) {
                if entry.reflectionCompleted {
                    FeelingFace(kind: entry.feelingKind).frame(width: 40, height: 40)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Still worth it?").font(KFont.headline).foregroundStyle(KColor.label)
                    Text(String(localized: "\(entry.name) · \(KeepiFormat.currency(entry.value)) · \(daysAgo) days ago"))
                        .font(KFont.footnote).foregroundStyle(KColor.labelSecondary).lineLimit(2)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: KSpace.xs) { answers }
                VStack(spacing: KSpace.xs) { answers }
            }
        }
        .kCard()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var answers: some View {
        Button { answer(true) } label: { Label("Worth it", systemImage: "hand.thumbsup.fill").lineLimit(1).frame(maxWidth: .infinity) }
            .buttonStyle(.kPillSoft)
        Button { answer(false) } label: { Label("Would skip", systemImage: "hand.thumbsdown.fill").lineLimit(1).frame(maxWidth: .infinity) }
            .buttonStyle(.kPillSoft)
    }

    private func answer(_ value: Bool) {
        KHaptics.success()
        let updated = TransactionModel(
            id: entry.id, name: entry.name, value: entry.value, envelopeId: entry.envelopeId,
            feeling: entry.feeling, date: entry.date, reflectionCompleted: entry.reflectionCompleted,
            worthIt: value, spendingIntent: entry.spendingIntent, type: entry.type,
            note: entry.note, journalEntry: entry.journalEntry, importMetadata: entry.importMetadata
        )
        interactor.updateTransaction(transaction: updated)
    }
}
