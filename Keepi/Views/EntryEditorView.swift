import SwiftUI

/// One sheet for adding and editing entries. Amount first, then what it was.
/// The feeling is optional: saving without one keeps the entry in "Reflect".
struct EntryEditorView: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @Environment(\.dismiss) private var dismiss

    private let existing: TransactionModel?
    var onSaved: ((TransactionModel) -> Void)? = nil

    @State private var type: TransactionType
    @State private var amountText: String
    @State private var title: String
    @State private var envelopeId: String
    @State private var date: Date
    @State private var feeling: FeelingKind?
    @State private var intent: SpendingIntent?
    @State private var worthIt: Bool?
    @State private var note: String

    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showNewEnvelope = false
    @State private var confirmDelete = false
    @State private var amountShake: CGFloat = 0
    @FocusState private var focus: Field?

    private enum Field { case amount, title, note }

    init(existing: TransactionModel? = nil, preset: QueuedPurchase? = nil, onSaved: ((TransactionModel) -> Void)? = nil) {
        self.existing = existing
        self.onSaved = onSaved
        let e = existing
        _type = State(initialValue: e?.type ?? .expense)
        _amountText = State(initialValue: e.map { KeepiFormat.editableAmount($0.value) } ?? "")
        _title = State(initialValue: e?.name ?? "")
        _envelopeId = State(initialValue: e?.envelopeId ?? "")
        _date = State(initialValue: e?.date ?? Date())
        _feeling = State(initialValue: (e?.reflectionCompleted ?? false) && e?.type == .expense ? e?.feelingKind : nil)
        _intent = State(initialValue: e?.spendingIntent)
        _worthIt = State(initialValue: e?.worthIt)
        _note = State(initialValue: e?.journalEntry ?? "")
    }

    private var isEditing: Bool { existing != nil }
    private var amount: Decimal? { CRUDValidation.normalizedDecimal(amountText) }
    private var canSave: Bool { amount != nil && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving }

    /// Recent distinct purchases for one-tap "repeat".
    private var recents: [TransactionModel] {
        var seen = Set<String>()
        return interactor.listTransactions.filter { t in
            let key = t.name.lowercased()
            guard !key.isEmpty, t.type == type, !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
        .prefix(6).map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.section) {
                    typePicker
                    amountField
                    titleField
                    envelopePicker
                    DatePicker("When", selection: $date, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                        .font(KFont.bodyBold)
                        .tint(KColor.primary)
                    if type == .expense {
                        reflectionSection
                    }
                    if isEditing {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete entry", systemImage: "trash")
                                .font(KFont.bodyBold)
                                .frame(maxWidth: .infinity, minHeight: KSpace.minTap)
                        }
                        .foregroundStyle(KColor.error)
                    }
                }
                .padding(KSpace.screen)
                .kReadableWidth()
            }
            .dragDismissesKeyboard()
            .kScreenBackground()
            .safeAreaInset(edge: .bottom) { saveBar }
            .navigationTitle(isEditing ? "Edit entry" : "New entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(KColor.primary)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }.font(KFont.bodyBold)
                }
            }
            .sheet(isPresented: $showNewEnvelope) {
                EnvelopeEditorView { created in envelopeId = created.id }
                    .environmentObject(interactor)
            }
            .alert("Couldn't save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { delete() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This can't be undone.")
            }
            .onAppear {
                if !isEditing {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { focus = .amount }
                }
            }
        }
        .tint(KColor.primary)
    }

    // MARK: Sections

    private var typePicker: some View {
        HStack(spacing: KSpace.xs) {
            KChip(title: "Expense", isSelected: type == .expense) { type = .expense }
            KChip(title: "Income", isSelected: type == .income) { type = .income }
            KChip(title: "Transfer", isSelected: type == .transfer) { type = .transfer }
        }
    }

    private var amountField: some View {
        VStack(alignment: .leading, spacing: KSpace.xs) {
            Text("Amount").font(KFont.caption).textCase(.uppercase).foregroundStyle(KColor.labelSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Locale.current.currencySymbol ?? "$")
                    .font(KFont.title)
                    .foregroundStyle(KColor.labelTertiary)
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(KFont.amountHero)
                    .foregroundStyle(KColor.label)
                    .focused($focus, equals: .amount)
                    .accessibilityLabel("Amount")
            }
            .offset(x: amountShake)
        }
        .kCard()
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: KSpace.s) {
            Text("What was it?").font(KFont.headline).foregroundStyle(KColor.label)
            TextField("Coffee, groceries, new shoes…", text: $title)
                .font(KFont.body)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.next)
                .focused($focus, equals: .title)
                .padding(.horizontal, KSpace.m)
                .frame(minHeight: 50)
                .background(KColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(KColor.separator, lineWidth: KBorder.hairline))
            if !isEditing && !recents.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: KSpace.xs) {
                        ForEach(recents) { r in
                            Button { applyRecent(r) } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.counterclockwise").font(.caption.weight(.bold))
                                    Text(r.name).lineLimit(1)
                                }
                                .font(KFont.footnote.weight(.semibold))
                                .foregroundStyle(KColor.labelSecondary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 36)
                                .background(KColor.surfaceSecondary, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(String(localized: "Repeat \(r.name)"))
                        }
                    }
                }
            }
        }
    }

    private var envelopePicker: some View {
        VStack(alignment: .leading, spacing: KSpace.s) {
            Text("Envelope").font(KFont.headline).foregroundStyle(KColor.label)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: KSpace.xs) {
                    KChip(title: "None", systemImage: "tray", isSelected: envelopeId.isEmpty) { envelopeId = "" }
                    ForEach(interactor.listEnvelopes) { env in
                        KChip(title: LocalizedStringKey(env.name), systemImage: EnvelopeIcon.symbol(for: env.icon), isSelected: envelopeId == env.id) {
                            envelopeId = env.id
                        }
                    }
                    KChip(title: "New", systemImage: "plus", isSelected: false) { showNewEnvelope = true }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var reflectionSection: some View {
        VStack(alignment: .leading, spacing: KSpace.l) {
            VStack(alignment: .leading, spacing: KSpace.s) {
                HStack {
                    Text("How did it feel?").font(KFont.headline).foregroundStyle(KColor.label)
                    Spacer()
                    if feeling != nil {
                        Button("Clear") { KMotion.perform(KMotion.quick) { feeling = nil } }
                            .font(KFont.subheadlineBold)
                    }
                }
                HStack(spacing: 0) {
                    ForEach(FeelingKind.allCases) { kind in
                        Button {
                            KHaptics.tap()
                            KMotion.perform(KMotion.spring) { feeling = kind }
                        } label: {
                            VStack(spacing: 6) {
                                FeelingFace(kind: kind, muted: feeling != nil && feeling != kind)
                                    .frame(width: 48, height: 48)
                                    .scaleEffect(feeling == kind && !KMotion.reduceMotion ? 1.1 : 1)
                                Text(kind.title)
                                    .font(KFont.footnote.weight(feeling == kind ? .bold : .regular))
                                    .foregroundStyle(feeling == kind ? KColor.label : KColor.labelSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity, minHeight: 80)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(kind.title)
                        .accessibilityAddTraits(feeling == kind ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.vertical, KSpace.xs)
                .background(KColor.surface, in: RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
                if feeling == nil {
                    Label("Skip it for now — it'll wait in Reflect.", systemImage: "clock")
                        .font(KFont.footnote)
                        .foregroundStyle(KColor.labelSecondary)
                }
            }

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Was it planned?").font(KFont.headline).foregroundStyle(KColor.label)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: KSpace.xs) { intentChips }
                    VStack(alignment: .leading, spacing: KSpace.xs) { intentChips }
                }
            }

            if isEditing {
                VStack(alignment: .leading, spacing: KSpace.s) {
                    Text("Still worth it?").font(KFont.headline).foregroundStyle(KColor.label)
                    HStack(spacing: KSpace.xs) {
                        KChip(title: "Worth it", systemImage: "hand.thumbsup.fill", isSelected: worthIt == true) { worthIt = worthIt == true ? nil : true }
                        KChip(title: "Would skip", systemImage: "hand.thumbsdown.fill", isSelected: worthIt == false) { worthIt = worthIt == false ? nil : false }
                    }
                }
            }

            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Why did you buy it?").font(KFont.headline).foregroundStyle(KColor.label)
                TextField("A short note for future you (optional)", text: $note, axis: .vertical)
                    .lineLimit(2...5)
                    .font(KFont.body)
                    .focused($focus, equals: .note)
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

    private var saveBar: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.5)
            Button(action: save) {
                HStack(spacing: KSpace.xs) {
                    if isSaving { ProgressView().tint(KColor.onPrimary) }
                    Text(saveTitle)
                }
            }
            .buttonStyle(.kPrimary)
            .disabled(!canSave)
            .padding(.horizontal, KSpace.screen)
            .padding(.vertical, KSpace.s)
            .kReadableWidth()
        }
        .background { KColor.background.ignoresSafeArea(edges: .bottom) } // also behind the keyboard's Done button
    }

    private var saveTitle: LocalizedStringKey {
        if isSaving { return "Saving…" }
        if type == .expense && feeling == nil && !isEditing { return "Save · reflect later" }
        return "Save entry"
    }

    // MARK: Actions

    private func applyRecent(_ r: TransactionModel) {
        KHaptics.tap()
        title = r.name
        envelopeId = interactor.listEnvelopes.contains { $0.id == r.envelopeId } ? r.envelopeId : ""
        if amount == nil { amountText = KeepiFormat.editableAmount(r.value) }
    }

    private func save() {
        guard let amount, canSave else {
            if !KMotion.reduceMotion {
                withAnimation(.default) { amountShake = 5 }
                withAnimation(.default.delay(0.08)) { amountShake = -3.5 }
                withAnimation(.default.delay(0.16)) { amountShake = 0 }
            }
            KHaptics.warning()
            return
        }
        let reflected = type != .expense || feeling != nil
        let entry = TransactionModel(
            id: existing?.id ?? TradeIdentity.make(),
            name: title.trimmingCharacters(in: .whitespacesAndNewlines),
            value: amount,
            envelopeId: envelopeId,
            feeling: (feeling ?? .okay).rawValue,
            date: date,
            reflectionCompleted: reflected,
            worthIt: type == .expense ? worthIt : nil,
            spendingIntent: type == .expense ? intent : nil,
            type: type,
            note: existing?.note ?? "",
            journalEntry: note.trimmingCharacters(in: .whitespacesAndNewlines),
            importMetadata: existing?.importMetadata
        )
        isSaving = true
        let completion: (Error?) -> Void = { error in
            DispatchQueue.main.async {
                isSaving = false
                if let error {
                    errorMessage = error.localizedDescription
                    return
                }
                KHaptics.success()
                onSaved?(entry)
                dismiss()
            }
        }
        if isEditing {
            interactor.updateTransaction(transaction: entry, completion: completion)
        } else {
            interactor.addTransaction(transaction: entry, completion: completion)
        }
    }

    private func delete() {
        guard let existing else { return }
        isSaving = true
        interactor.removeTransaction(id: existing.id) { error in
            DispatchQueue.main.async {
                isSaving = false
                if let error { errorMessage = error.localizedDescription } else { dismiss() }
            }
        }
    }
}
