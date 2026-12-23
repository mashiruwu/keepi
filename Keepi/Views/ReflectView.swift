import SwiftUI

enum ReflectionItem: Identifiable, Equatable {
    case draft(ImportedEntryDraft)
    case transaction(TransactionModel)

    var id: String {
        switch self {
        case .draft(let draft): return draft.id.uuidString
        case .transaction(let transaction): return transaction.id
        }
    }

    static func == (lhs: ReflectionItem, rhs: ReflectionItem) -> Bool { lhs.id == rhs.id }

    var date: Date {
        switch self {
        case .draft(let draft): return draft.date
        case .transaction(let transaction): return transaction.date
        }
    }
}

/// One purchase at a time: how did it feel, was it planned, worth it?
struct ReflectView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var interactor: HomeInteractor
    @EnvironmentObject private var premiumManager: StoreKitPremiumManager
    @ObservedObject private var draftManager = DraftManager.shared

    @State private var skippedIDs: [String] = []
    @State private var draftTitle = ""
    @State private var envelopeId = ""
    @State private var feeling: FeelingKind?
    @State private var intent: SpendingIntent?
    @State private var worthIt: Bool?
    @State private var note = ""
    @FocusState private var isTyping: Bool
    @State private var smartMatchId: String?
    @State private var smartMatchReason: String?
    @State private var loadedItemID: String?

    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showPaywall = false
    @State private var reflectedThisSession = 0

    private var pendingItems: [ReflectionItem] {
        let drafts = premiumManager.canUse(.reviewInbox) ? draftManager.drafts.map { ReflectionItem.draft($0) } : []
        let entries = interactor.listTransactions
            .filter { $0.type == .expense && !$0.reflectionCompleted }
            .sorted { $0.date > $1.date }
            .map { ReflectionItem.transaction($0) }
        let all = entries + drafts
        // Skipped items move to the back of the queue.
        return all.filter { !skippedIDs.contains($0.id) } + all.filter { skippedIDs.contains($0.id) }
    }

    private var current: ReflectionItem? { pendingItems.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.l) {
                    KScreenHeader(title: "Reflect", subtitle: subtitle) {
                        if current != nil { FrogMascot(mood: feeling == nil ? .thinking : .greeting).frame(width: 72, height: 72) }
                    }
                    if !premiumManager.canUse(.reviewInbox), !draftManager.drafts.isEmpty { lockedImportsBanner }
                    if let item = current {
                        form(for: item)
                            .id(item.id)
                            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                    } else if interactor.isLoading {
                        KStateView(kind: .loading, title: "Opening your journal…")
                    } else {
                        emptyState
                    }
                }
                .padding(.horizontal, KSpace.screen)
                .padding(.top, KSpace.xs)
                .padding(.bottom, KSpace.section)
                .kReadableWidth()
            }
            .dragDismissesKeyboard()
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTyping = false }.font(KFont.bodyBold)
                }
            }
            .statusBarBacking()
            .kScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) { if current != nil { actionBar } }
        }
        .onAppear(perform: loadCurrentIfNeeded)
        .onChange(of: current?.id) { _ in loadCurrentIfNeeded() }
        .alert("Couldn't save reflection", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private var subtitle: LocalizedStringKey? {
        let n = pendingItems.count
        if n == 0 { return nil }
        return n == 1 ? "1 purchase left" : LocalizedStringKey(String(localized: "\(n) purchases left"))
    }

    // MARK: Form

    private func form(for item: ReflectionItem) -> some View {
        VStack(alignment: .leading, spacing: KSpace.section) {
            summary(for: item)

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("How did it feel?").font(KFont.headline).foregroundStyle(KColor.label)
                HStack(spacing: 0) {
                    ForEach(FeelingKind.allCases) { kind in
                        Button {
                            KHaptics.tap()
                            KMotion.perform(KMotion.spring) { feeling = kind }
                        } label: {
                            VStack(spacing: 6) {
                                FeelingFace(kind: kind, muted: feeling != nil && feeling != kind)
                                    .frame(width: 50, height: 50)
                                    .scaleEffect(feeling == kind && !KMotion.reduceMotion ? 1.1 : 1)
                                Text(kind.title).font(KFont.footnote.weight(feeling == kind ? .bold : .regular))
                                    .foregroundStyle(feeling == kind ? KColor.label : KColor.labelSecondary)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(kind.title)
                        .accessibilityAddTraits(feeling == kind ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.vertical, KSpace.xs)
                .background(KColor.surface, in: RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
            }

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Was it planned?").font(KFont.headline).foregroundStyle(KColor.label)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: KSpace.xs) { intentChips }
                    VStack(alignment: .leading, spacing: KSpace.xs) { intentChips }
                }
            }

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Would you buy it again?").font(KFont.headline).foregroundStyle(KColor.label)
                HStack(spacing: KSpace.xs) {
                    KChip(title: "Yes", systemImage: "hand.thumbsup.fill", isSelected: worthIt == true) { worthIt = worthIt == true ? nil : true }
                    KChip(title: "No", systemImage: "hand.thumbsdown.fill", isSelected: worthIt == false) { worthIt = worthIt == false ? nil : false }
                }
            }

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Why did you buy it?").font(KFont.headline).foregroundStyle(KColor.label)
                TextField("A short note for future you (optional)", text: $note, axis: .vertical)
                    .focused($isTyping)
                    .lineLimit(2...5)
                    .font(KFont.body)
                    .padding(KSpace.m)
                    .background(KColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(KColor.separator, lineWidth: KBorder.hairline))
            }
        }
    }

    @ViewBuilder private var intentChips: some View {
        KChip(title: "Planned", isSelected: intent == .planned) { intent = intent == .planned ? nil : .planned }
        KChip(title: "Impulsive", isSelected: intent == .impulsive) { intent = intent == .impulsive ? nil : .impulsive }
        KChip(title: "Not sure", isSelected: intent == .unsure) { intent = intent == .unsure ? nil : .unsure }
    }

    @ViewBuilder private func summary(for item: ReflectionItem) -> some View {
        switch item {
        case .transaction(let entry):
            VStack(alignment: .leading, spacing: KSpace.m) {
                HStack(spacing: KSpace.s) {
                    EnvelopeBadge(icon: interactor.listEnvelopes.first { $0.id == entry.envelopeId }?.icon ?? "", id: entry.envelopeId, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.name).font(KFont.title3).foregroundStyle(KColor.label).lineLimit(2)
                        Text(interactor.getEnvelopeNameById(id: entry.envelopeId)).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    }
                }
                Line().stroke(KColor.fillStrong, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])).frame(height: 1.5)
                KAdaptiveRow(alignment: .firstTextBaseline) {
                    Text(entry.date.formatted(date: .abbreviated, time: .shortened)).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: KSpace.xs) }
                    Text(KeepiFormat.currency(entry.value)).font(KFont.title.monospacedDigit()).foregroundStyle(KColor.label).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .padding(KSpace.m)
            .padding(.bottom, KSpace.xs)
            .background(KColor.surface, in: ReceiptShape())
            .kElevation()
            .accessibilityElement(children: .combine)
        case .draft(let draft):
            VStack(alignment: .leading, spacing: KSpace.s) {
                HStack {
                    Label("Imported", systemImage: "arrow.down.doc").font(KFont.caption).foregroundStyle(KColor.primary)
                    Spacer()
                    Text(KeepiFormat.currency(draft.amount < 0 ? -draft.amount : draft.amount))
                        .font(KFont.title3.monospacedDigit()).foregroundStyle(KColor.label)
                }
                TextField("Title", text: $draftTitle)
                    .submitLabel(.done)
                    .font(KFont.title3)
                    .padding(.horizontal, KSpace.s).frame(minHeight: 46)
                    .background(KColor.surfaceSecondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(draft.date.formatted(date: .abbreviated, time: .omitted)).font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                if let reason = smartMatchReason, smartMatchId == envelopeId {
                    Label(reason, systemImage: "wand.and.stars").font(KFont.footnote).foregroundStyle(KColor.primary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: KSpace.xs) {
                        KChip(title: "None", isSelected: envelopeId.isEmpty) { envelopeId = "" }
                        ForEach(interactor.listEnvelopes) { env in
                            KChip(title: LocalizedStringKey(env.name), systemImage: EnvelopeIcon.symbol(for: env.icon), isSelected: envelopeId == env.id) { envelopeId = env.id }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .kCard()
        }
    }

    private var actionBar: some View {
        HStack(spacing: KSpace.s) {
            Button("Skip") {
                guard let id = current?.id else { return }
                KMotion.perform { skippedIDs.removeAll { $0 == id }; skippedIDs.append(id) }
            }
            .buttonStyle(.kSecondary)
            .frame(maxWidth: typeSize.isAccessibilitySize ? 140 : 110)
            .disabled(pendingItems.count < 2 || isSaving)

            Button { if let current { save(current) } } label: {
                HStack { if isSaving { ProgressView().tint(KColor.onPrimary) }; Text(feeling == nil ? "Pick a feeling" : "Save").lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8) }
            }
            .buttonStyle(.kPrimary)
            .disabled(feeling == nil || isSaving)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // the bar stays in one line and leaves room to read
        .padding(.horizontal, KSpace.screen)
        .padding(.vertical, KSpace.s)
        .background { KColor.background.ignoresSafeArea(edges: .bottom) } // also behind the keyboard's Done button
        .kReadableWidth()
    }

    private var lockedImportsBanner: some View {
        Button { showPaywall = true } label: {
            HStack(spacing: KSpace.s) {
                Image(systemName: "lock.fill").foregroundStyle(KColor.primary)
                    .frame(width: 40, height: 40).background(KColor.primarySoft, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "\(draftManager.drafts.count) imported entries waiting")).font(KFont.headline).foregroundStyle(KColor.label)
                    Text("Reviewing imports is part of Keepi Plus.").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(KColor.labelTertiary)
            }
            .kCard()
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: KSpace.s) {
            SceneArtwork(scene: .allReflected, height: 170)
            Text(reflectedThisSession > 0 ? "All caught up!" : "Nothing to reflect on")
                .font(KFont.title3).foregroundStyle(KColor.label)
            Text(reflectedThisSession > 0
                 ? LocalizedStringKey(String(localized: "You reflected on \(reflectedThisSession) purchases. Future you says thanks."))
                 : "Purchases you save without a feeling wait here until you're ready.")
                .font(KFont.subheadline).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, KSpace.section)
    }

    // MARK: Logic

    private func loadCurrentIfNeeded() {
        guard let item = current else { loadedItemID = nil; return }
        guard loadedItemID != item.id else { return }
        loadedItemID = item.id
        feeling = nil
        worthIt = nil
        smartMatchId = nil
        smartMatchReason = nil
        switch item {
        case .draft(let draft):
            draftTitle = draft.originalTitle
            intent = draft.spendingIntent
            note = draft.description ?? ""
            if premiumManager.canUse(.smartCategorization),
               let match = SmartMatcher.suggestEnvelope(for: draft, history: interactor.listTransactions, merchantRules: interactor.merchantRules, categoryMappings: interactor.categoryMappings) {
                smartMatchId = match.envelopeID
                smartMatchReason = match.reason
            }
            envelopeId = draft.suggestedEnvelopeID ?? smartMatchId ?? ""
        case .transaction(let entry):
            draftTitle = entry.name
            intent = entry.spendingIntent
            worthIt = entry.worthIt
            note = entry.journalEntry.isEmpty ? entry.note : entry.journalEntry
            envelopeId = entry.envelopeId
        }
    }

    private func save(_ item: ReflectionItem) {
        guard !isSaving, let feeling else { return }
        isSaving = true
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        switch item {
        case .draft(let draft):
            let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                isSaving = false
                errorMessage = String(localized: "Enter a title before saving.")
                return
            }
            let isExpense = draft.amount < 0
            let transaction = TransactionModel(
                id: TradeIdentity.make(),
                name: title,
                value: isExpense ? -draft.amount : draft.amount,
                envelopeId: envelopeId,
                feeling: feeling.rawValue,
                date: draft.date,
                reflectionCompleted: true,
                worthIt: worthIt,
                spendingIntent: intent,
                type: isExpense ? .expense : .income,
                journalEntry: trimmedNote,
                importMetadata: ImportMetadata(sourceType: "csv", sourceFingerprint: draft.sourceFingerprint, originalTitle: draft.originalTitle, importedAt: Date())
            )
            interactor.addTransaction(transaction: transaction) { error in
                DispatchQueue.main.async {
                    if let error {
                        isSaving = false
                        errorMessage = error.localizedDescription
                        return
                    }
                    saveLearnedCategorization(for: draft)
                    do {
                        try draftManager.removeDraft(id: draft.id)
                    } catch {
                        errorMessage = String(localized: "The entry was saved, but Keepi couldn't remove its local import draft. It will be ignored as a duplicate next time.")
                    }
                    finishSave()
                }
            }
        case .transaction(let entry):
            let updated = TransactionModel(
                id: entry.id, name: entry.name, value: entry.value, envelopeId: entry.envelopeId,
                feeling: feeling.rawValue, date: entry.date, reflectionCompleted: true,
                worthIt: worthIt, spendingIntent: intent, type: entry.type, note: entry.note,
                journalEntry: trimmedNote, importMetadata: entry.importMetadata
            )
            interactor.updateTransaction(transaction: updated) { error in
                DispatchQueue.main.async {
                    if let error {
                        isSaving = false
                        errorMessage = error.localizedDescription
                        return
                    }
                    finishSave()
                }
            }
        }
    }

    private func finishSave() {
        isSaving = false
        KHaptics.success()
        KMotion.perform { reflectedThisSession += 1 }
    }

    private func saveLearnedCategorization(for draft: ImportedEntryDraft) {
        guard !envelopeId.isEmpty else { return }
        let normalizedTitle = MerchantNormalizer.normalize(draft.originalTitle)
        if var rule = interactor.merchantRules.first(where: { $0.pattern == normalizedTitle && $0.matchType == .normalizedExact }) {
            rule.envelopeID = envelopeId
            rule.useCount += 1
            rule.lastUsedAt = Date()
            interactor.rulesListManager.saveRule(rule)
        } else {
            interactor.rulesListManager.saveRule(MerchantEnvelopeRule(id: UUID().uuidString, pattern: normalizedTitle, matchType: .normalizedExact, envelopeID: envelopeId, useCount: 1, lastUsedAt: Date()))
        }
        if let category = draft.originalCategory?.trimmingCharacters(in: .whitespacesAndNewlines), !category.isEmpty {
            interactor.rulesListManager.saveMapping(ExternalCategoryMapping(sourceCategory: category, envelopeID: envelopeId))
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
