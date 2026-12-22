import SwiftUI
import FirebaseAuth
import WidgetKit
import StoreKit

struct MainTabView: View {
    @StateObject private var interactor = HomeInteractor(
        transactionListManager: TransactionListManager(),
        envelopeListManager: EnvelopeListManager()
    )
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: MainTab = {
        switch MockData.scene {
        case "journal": .entries
        case "reflect": .reflect
        case "insights": .insights
        default: .today
        }
    }()
    @State private var addEntryRequest = UUID()
    @ObservedObject private var draftManager = DraftManager.shared
    @ObservedObject private var habits = HabitStore.shared

    private var pendingBadge: Int {
        interactor.listTransactions.filter { $0.type == .expense && !$0.reflectionCompleted }.count + draftManager.drafts.count
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView(selectedTab: $selectedTab, addEntryRequest: addEntryRequest)
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(MainTab.today)

            EntriesTabView()
                .tabItem { Label("Journal", systemImage: "book.closed.fill") }
                .tag(MainTab.entries)

            ReflectView()
                .tabItem { Label("Reflect", systemImage: "sparkles") }
                .badge(pendingBadge)
                .tag(MainTab.reflect)

            PremiumInsightsView()
                .tabItem { Label("Insights", systemImage: "chart.bar.xaxis") }
                .tag(MainTab.insights)
        }
        .environmentObject(interactor)
        .tint(KColor.primary)
        .onAppear {
            signInAnonymouslyIfNeeded()
            if MockData.scene == "entry" { openNewEntry() }
        }
        .onChange(of: widgetSnapshotRefreshKey) { _ in updateWidgetSnapshot() }
        // Entries arrive before loading ends, so write once more when it does.
        .onChange(of: interactor.isLoading) { loading in if !loading { updateWidgetSnapshot() } }
        .onChange(of: habits.noSpendDays) { _ in updateWidgetSnapshot() }
        .onChange(of: scenePhase) { phase in
            if phase == .active, !interactor.isLoading { interactor.flushQuickLogQueue() }
        }
        .onReceive(NotificationCenter.default.publisher(for: QuickLogQueue.didChange)) { _ in
            if !interactor.isLoading { interactor.flushQuickLogQueue() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .keepiOpenNewEntry)) { _ in openNewEntry() }
        .onOpenURL { url in handleDeepLink(url) }
        .alert("Something went wrong", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) { interactor.errorMessage = nil }
        } message: {
            Text(interactor.errorMessage ?? String(localized: "Please try again."))
        }
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(get: { interactor.errorMessage != nil }, set: { if !$0 { interactor.errorMessage = nil } })
    }

    private var widgetSnapshotRefreshKey: String {
        interactor.listTransactions
            .map { "\($0.id)-\($0.value)-\($0.date.timeIntervalSince1970)-\($0.reflectionCompleted)" }
            .joined(separator: "|")
    }

    private func signInAnonymouslyIfNeeded() {
        if MockData.isEnabled || Auth.auth().currentUser != nil {
            interactor.loadData()
            return
        }
        Auth.auth().signInAnonymously { _, error in
            if error != nil {
                interactor.isLoading = false
                interactor.loadFailed = true
                return
            }
            interactor.loadData()
        }
    }

    private func openNewEntry() {
        selectedTab = .today
        addEntryRequest = UUID()
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "keepi" else { return }
        switch url.host {
        case "add": openNewEntry()
        case "reflect": selectedTab = .reflect
        default: selectedTab = .today
        }
    }

    private func updateWidgetSnapshot() {
        // Never overwrite the widget with an empty journal while loading or after a failed load.
        guard !interactor.isLoading, !interactor.loadFailed else { return }
        let dates = HabitEngine.activityDates(interactor.listTransactions)
        DailyWidgetDataStore.save(
            trades: interactor.listTransactions,
            streak: HabitEngine.currentStreak(entryDates: dates, noSpendDays: habits.noSpendDays),
            week: HabitEngine.lastSevenDays(entryDates: dates, noSpendDays: habits.noSpendDays)
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}

enum MainTab {
    case today
    case entries
    case reflect
    case insights
}

// MARK: - Journal

private struct EntriesTabView: View {
    @EnvironmentObject private var interactor: HomeInteractor

    @State private var searchText = ""
    @State private var filter: EntryFilter = .all
    @State private var showNewEntry = false
    @State private var showNewEnvelope = false
    @State private var editingEntry: TransactionModel?
    @State private var detailEnvelope: EnvelopeID?

    private struct EnvelopeID: Identifiable { let id: String }

    private var filtered: [TransactionModel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return interactor.listTransactions.filter { entry in
            let matchesSearch = query.isEmpty || [entry.name, interactor.getEnvelopeNameById(id: entry.envelopeId), entry.journalEntry]
                .joined(separator: " ").lowercased().contains(query)
            return matchesSearch && filter.matches(entry)
        }
        .sorted { $0.date > $1.date }
    }

    private var groups: [(day: Date, entries: [TransactionModel])] {
        let grouped = Dictionary(grouping: filtered) { Calendar.current.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: KSpace.m, pinnedViews: []) {
                    KScreenHeader(title: "Journal") {
                        Menu {
                            Button { showNewEntry = true } label: { Label("New entry", systemImage: "plus") }
                            Button { showNewEnvelope = true } label: { Label("New envelope", systemImage: "tray.and.arrow.down") }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(KColor.onPrimary)
                                .frame(width: KSpace.minTap, height: KSpace.minTap)
                                .background(KColor.primary, in: Circle())
                        }
                        .accessibilityLabel("Add")
                    }
                    envelopes
                    KSearchField(placeholder: "Search entries, envelopes, notes", text: $searchText)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: KSpace.xs) {
                            ForEach(EntryFilter.allCases, id: \.self) { f in
                                KChip(title: f.title, isSelected: filter == f) { filter = f }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    content
                }
                .padding(.horizontal, KSpace.screen)
                .padding(.top, KSpace.xs)
                .padding(.bottom, KSpace.section)
                .kReadableWidth()
            }
            .refreshable { interactor.loadData() }
            .scrollDismissesKeyboard(.immediately)
            .statusBarBacking()
            .kScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showNewEntry) { EntryEditorView().environmentObject(interactor) }
        .sheet(isPresented: $showNewEnvelope) { EnvelopeEditorView().environmentObject(interactor) }
        .sheet(item: $editingEntry) { EntryEditorView(existing: $0).environmentObject(interactor) }
        .sheet(item: $detailEnvelope) { EnvelopeDetailSheet(envelopeId: $0.id).environmentObject(interactor) }
    }

    private var envelopes: some View {
        VStack(alignment: .leading, spacing: KSpace.xs) {
            KSectionHeader(title: "Envelopes · this month")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: KSpace.xs) {
                    ForEach(interactor.listEnvelopes) { env in
                        Button { detailEnvelope = EnvelopeID(id: env.id) } label: {
                            EnvelopeTile(envelope: env, spent: interactor.spent(forEnvelopeId: env.id))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { showNewEnvelope = true } label: {
                        VStack(spacing: KSpace.xs) {
                            Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(KColor.primary)
                                .frame(width: 36, height: 36).background(KColor.primarySoft, in: Circle())
                            Text(interactor.listEnvelopes.isEmpty ? "Create your first envelope" : "New envelope")
                                .font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.labelSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(KSpace.s)
                        .frame(width: interactor.listEnvelopes.isEmpty ? 200 : 120)
                        .frame(maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(KColor.fillStrong, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    }
                    .buttonStyle(.plain)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder private var content: some View {
        if interactor.isLoading && interactor.listTransactions.isEmpty {
            KStateView(kind: .loading, title: "Opening your journal…")
        } else if interactor.loadFailed && interactor.listTransactions.isEmpty {
            KStateView(kind: .error, title: "Couldn't load your journal", message: "Check your connection and try again.", actionTitle: "Try again") { interactor.loadData() }
        } else if interactor.listTransactions.isEmpty {
            KStateView(kind: .empty(.emptyJournal), title: "Your journal is empty", message: "Log a purchase or import a statement to start seeing your story.", actionTitle: "Log a purchase") { showNewEntry = true }
        } else if filtered.isEmpty {
            KStateView(kind: .empty(.lookBack), title: "No entries match", message: "Try a different search or filter.", actionTitle: "Clear filters") {
                searchText = ""
                filter = .all
            }
        } else {
            ForEach(groups, id: \.day) { group in
                VStack(alignment: .leading, spacing: KSpace.xs) {
                    KSectionHeader(title: LocalizedStringKey(dayTitle(group.day)), trailing: AnyView(
                        Text(KeepiFormat.currency(group.entries.reduce(0) { $0 + $1.spendingAmount }))
                            .font(KFont.caption.monospacedDigit()).foregroundStyle(KColor.labelSecondary)
                    ))
                    ForEach(group.entries) { entry in
                        Button { editingEntry = entry } label: {
                            EntryRow(entry: entry, envelopeName: interactor.getEnvelopeNameById(id: entry.envelopeId))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return String(localized: "Today") }
        if Calendar.current.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

private enum EntryFilter: CaseIterable {
    case all, pendingReflection, worthIt, wouldSkip, income

    var title: LocalizedStringKey {
        switch self {
        case .all: return "All"
        case .pendingReflection: return "To reflect"
        case .worthIt: return "Worth it"
        case .wouldSkip: return "Would skip"
        case .income: return "Income"
        }
    }

    func matches(_ e: TransactionModel) -> Bool {
        switch self {
        case .all: return true
        case .pendingReflection: return e.type == .expense && !e.reflectionCompleted
        case .worthIt: return e.worthIt == true
        case .wouldSkip: return e.worthIt == false
        case .income: return e.type == .income
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage("notFirstTime") private var notFirstTime = true
    @ObservedObject private var reminders = ReminderManager.shared

    @State private var reminderTime = ReminderManager.shared.time
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var errorText: String?
    @State private var showPaywall = false
    @State private var exportURL: URL?
    @State private var reminderDenied = false

    private let privacyPolicyURL = URL(string: "https://github.com/mashiruwu/keepi/blob/main/PRIVACY.md")!
    private let supportURL = URL(string: "mailto:candidohdiego@gmail.com?subject=Keepi%20Support")!

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if premiumManager.hasPremium {
                        Label("Keepi Plus is active", systemImage: "checkmark.seal.fill").foregroundStyle(KColor.primary)
                        Link(destination: URL(string: "https://apps.apple.com/account/subscriptions")!) {
                            Label("Manage subscription", systemImage: "creditcard")
                        }
                    } else {
                        Button { showPaywall = true } label: {
                            HStack(spacing: KSpace.s) {
                                FrogMascot(mood: .calm, animated: false).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Keepi Plus").font(KFont.headline).foregroundStyle(KColor.label)
                                    Text("All insights, weekly review and imports").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary)
                            }
                        }
                    }
                }

                Section {
                    Toggle(isOn: Binding(get: { reminders.isEnabled }, set: { on in
                        if on {
                            Task { reminderDenied = !(await reminders.enable(at: reminderTime)) }
                        } else {
                            reminders.disable()
                        }
                    })) {
                        Label("Daily reminder", systemImage: "bell.fill")
                    }
                    if reminders.isEnabled {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .onChange(of: reminderTime) { t in
                                reminders.time = t
                                reminders.reschedule()
                            }
                    }
                } header: { Text("Habit") } footer: {
                    Text(reminderDenied ? "Notifications are off for Keepi. Turn them on in iOS Settings." : "One gentle nudge a day to log or mark a no-spend day.")
                }

                Section("Your data") {
                    Button { export() } label: { Label("Export entries (CSV)", systemImage: "square.and.arrow.up") }
                        .disabled(interactor.listTransactions.isEmpty)
                    CSVImportLauncherButton {
                        HStack {
                            Label("Import statement (CSV)", systemImage: "arrow.down.doc")
                            Spacer()
                            if !premiumManager.canUse(.csvImport) { Image(systemName: "lock.fill").foregroundStyle(KColor.labelTertiary) }
                        }
                        .contentShape(Rectangle())
                    }
                    NavigationLink { PrivacyDetailsView() } label: { Label("How Keepi uses your data", systemImage: "lock.shield") }
                    Link(destination: privacyPolicyURL) { Label("Privacy policy", systemImage: "hand.raised.fill") }
                }

                Section("Support") {
                    Link(destination: supportURL) { Label("Contact support", systemImage: "envelope.fill") }
                    Button {
                        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                            SKStoreReviewController.requestReview(in: scene)
                        }
                    } label: { Label("Rate Keepi", systemImage: "star.fill") }
                }

                Section {
                    Button(role: .destructive) { showDeleteConfirmation = true } label: {
                        HStack {
                            Label("Delete my data", systemImage: "trash.fill")
                            Spacer()
                            if isDeleting { ProgressView() }
                        }
                    }
                    .disabled(isDeleting)
                } footer: {
                    Text("Deletes your entries, envelopes, reflections and anonymous Keepi account.")
                }
            }
            .tint(KColor.primary)
            .scrollContentBackground(.hidden)
            .kScreenBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Delete all Keepi data?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete permanently", role: .destructive) { deleteAccountData() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This cannot be undone.") }
            .alert("Something went wrong", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(item: Binding(get: { exportURL.map(ShareItem.init) }, set: { if $0 == nil { exportURL = nil } })) { item in
                ShareSheet(items: [item.url])
            }
        }
    }

    private func export() {
        let csv = CSVExporter.csv(for: interactor.listTransactions) { interactor.getEnvelopeNameById(id: $0) }
        do { exportURL = try CSVExporter.writeTemporaryFile(csv) } catch { errorText = error.localizedDescription }
    }

    private func deleteAccountData() {
        guard !isDeleting else { return }
        isDeleting = true
        interactor.deleteAccountData { error in
            DispatchQueue.main.async {
                isDeleting = false
                if let error {
                    errorText = error.localizedDescription
                    return
                }
                notFirstTime = false
                dismiss()
            }
        }
    }
}

struct ShareItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct PrivacyDetailsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.m) {
                PrivacySection(title: "Data stored", text: "Keepi stores an anonymous account identifier, your entries, envelope budgets, reflections, feelings and notes in Firebase so they sync and aren't lost. Pending CSV imports, no-spend days and reminder settings stay on this device, and a small daily summary is shared with the Keepi widget.")
                PrivacySection(title: "No bank login", text: "Keepi never asks for bank credentials. You decide what goes in your journal.")
                PrivacySection(title: "Purpose", text: "This data is used only to provide syncing, budgeting, reflection and reports. Keepi doesn't sell your data or use it for ads or cross-app tracking.")
                PrivacySection(title: "Retention and deletion", text: "Data stays until you delete it in Settings. Deleting removes the anonymous account, imported drafts, learned categorization rules, local habit data and the widget summary.")
            }
            .padding(KSpace.screen)
            .kReadableWidth()
        }
        .kScreenBackground()
        .navigationTitle("Your data")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PrivacySection: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: KSpace.xs) {
            Text(title).font(KFont.headline).foregroundStyle(KColor.label)
            Text(text).font(KFont.body).foregroundStyle(KColor.labelSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .kCard()
    }
}
