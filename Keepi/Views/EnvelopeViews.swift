import SwiftUI

// MARK: - Compact envelope tile (strip on the Entries screen)

struct EnvelopeTile: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let envelope: Envelope
    let spent: Decimal

    private var progress: Double? {
        guard let budget = envelope.monthlyBudget, budget > 0 else { return nil }
        return NSDecimalNumber(decimal: spent).doubleValue / NSDecimalNumber(decimal: budget).doubleValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KSpace.xs) {
            Text(envelope.name).font(KFont.subheadlineBold).foregroundStyle(KColor.label).lineLimit(1)
            Text(KeepiFormat.currency(spent)).font(KFont.headline.monospacedDigit()).foregroundStyle(KColor.label).lineLimit(1).minimumScaleFactor(0.7)
            if let progress, let budget = envelope.monthlyBudget {
                KProgressBar(value: progress)
                Text(progress > 1 ? String(localized: "Over by \(KeepiFormat.currency(spent - budget))") : String(localized: "\(KeepiFormat.currency(budget - spent)) left"))
                    .font(KFont.footnote)
                    .foregroundStyle(progress > 1 ? KColor.warning : KColor.labelSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            } else {
                Text("No budget").font(KFont.footnote).foregroundStyle(KColor.labelTertiary)
            }
        }
        .padding(KSpace.s)
        .padding(.top, 48)
        .frame(width: typeSize.isAccessibilitySize ? 290 : 168, alignment: .leading)
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                KColor.surface
                KTint.forID(envelope.id, large: true).frame(height: 40)
                EnvelopeFlap().fill(KTint.forID(envelope.id, large: true)).frame(height: 24).padding(.top, 20)
                EnvelopeFlap().stroke(KColor.label.opacity(0.12), lineWidth: 1.5).frame(height: 40)
                Image(systemName: EnvelopeIcon.symbol(for: envelope.icon))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(KColor.label.opacity(0.8))
                    .frame(width: 34, height: 34)
                    .background(KColor.surface, in: Circle())
                    .padding(.top, 18)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Create / edit envelope

struct EnvelopeEditorView: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @Environment(\.dismiss) private var dismiss

    @FocusState private var isTyping: Bool
    private let existing: Envelope?
    var onCreated: ((Envelope) -> Void)? = nil

    @State private var name: String
    @State private var icon: String
    @State private var budgetText: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirmDelete = false

    init(existing: Envelope? = nil, onCreated: ((Envelope) -> Void)? = nil) {
        self.existing = existing
        self.onCreated = onCreated
        _name = State(initialValue: existing?.name ?? "")
        _icon = State(initialValue: existing.map { EnvelopeIcon.symbol(for: $0.icon) } ?? EnvelopeIcon.choices[0])
        _budgetText = State(initialValue: existing?.monthlyBudget.map { KeepiFormat.editableAmount($0) } ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var budgetIsValid: Bool { budgetText.trimmingCharacters(in: .whitespaces).isEmpty || CRUDValidation.normalizedDecimal(budgetText) != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.section) {
                    HStack {
                        Spacer()
                        EnvelopeBadge(icon: icon, id: existing?.id ?? (CRUDValidation.envelopeId(from: trimmedName) ?? ""), size: 72)
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: KSpace.s) {
                        Text("Name").font(KFont.headline).foregroundStyle(KColor.label)
                        TextField("Groceries, Fun, Bills…", text: $name)
                            .submitLabel(.done)
                            .focused($isTyping)
                            .font(KFont.body)
                            .disabled(existing != nil)
                            .padding(.horizontal, KSpace.m).frame(minHeight: 50)
                            .background(KColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        if existing != nil {
                            Text("Names can't be changed after creating an envelope.").font(KFont.footnote).foregroundStyle(KColor.labelTertiary)
                        }
                    }
                    VStack(alignment: .leading, spacing: KSpace.s) {
                        Text("Monthly budget").font(KFont.headline).foregroundStyle(KColor.label)
                        TextField("Optional", text: $budgetText)
                            .focused($isTyping)
                            .keyboardType(.decimalPad)
                            .font(KFont.body.monospacedDigit())
                            .padding(.horizontal, KSpace.m).frame(minHeight: 50)
                            .background(KColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        if !budgetIsValid {
                            Text("Enter an amount like 150 or 150.50.").font(KFont.footnote).foregroundStyle(KColor.error)
                        }
                    }
                    VStack(alignment: .leading, spacing: KSpace.s) {
                        Text("Icon").font(KFont.headline).foregroundStyle(KColor.label)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: KSpace.xs)], spacing: KSpace.xs) {
                            ForEach(EnvelopeIcon.choices, id: \.self) { symbol in
                                Button { KHaptics.tap(); icon = symbol } label: {
                                    Image(systemName: symbol)
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(icon == symbol ? KColor.onPrimary : KColor.label)
                                        .frame(width: 52, height: 52)
                                        .background(icon == symbol ? KColor.primary : KColor.surface, in: RoundedRectangle(cornerRadius: KRadius.tile, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(EnvelopeIcon.spokenName(symbol))
                                .accessibilityAddTraits(icon == symbol ? .isSelected : [])
                            }
                        }
                    }
                    if existing != nil {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete envelope", systemImage: "trash").font(KFont.bodyBold).frame(maxWidth: .infinity, minHeight: KSpace.minTap)
                        }
                        .foregroundStyle(KColor.error)
                    }
                }
                .padding(KSpace.screen)
                .kReadableWidth()
            }
            .dragDismissesKeyboard()
            .kScreenBackground()
            .safeAreaInset(edge: .bottom) {
                Button(action: save) {
                    HStack { if isSaving { ProgressView().tint(KColor.onPrimary) }; Text(existing == nil ? "Create envelope" : "Save changes") }
                }
                .buttonStyle(.kPrimary)
                .disabled(trimmedName.isEmpty || !budgetIsValid || isSaving)
                .padding(.horizontal, KSpace.screen).padding(.vertical, KSpace.s)
                .background { KColor.background.ignoresSafeArea(edges: .bottom) } // also behind the keyboard's Done button
            }
            .navigationTitle(existing == nil ? "New envelope" : "Edit envelope")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                // The number pad has no key that closes it.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTyping = false }.font(KFont.bodyBold)
                }
            }
            .alert("Something went wrong", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage ?? "") }
            .confirmationDialog("Delete this envelope?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { delete() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Envelopes with entries can't be deleted. Move or delete those entries first.") }
        }
        .tint(KColor.primary)
    }

    private func save() {
        let budget = budgetText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : CRUDValidation.normalizedDecimal(budgetText)
        isSaving = true
        let done: (Error?) -> Void = { error in
            DispatchQueue.main.async {
                isSaving = false
                if let error { errorMessage = error.localizedDescription } else { KHaptics.success(); dismiss() }
            }
        }
        if var envelope = existing {
            envelope.icon = icon
            envelope.monthlyBudget = budget
            envelope.updatedAt = Date()
            interactor.updateEnvelope(envelope: envelope, completion: done)
        } else {
            guard let id = CRUDValidation.envelopeId(from: trimmedName) else { isSaving = false; return }
            let envelope = Envelope(id: id, name: trimmedName, icon: icon, monthlyBudget: budget, createdAt: Date(), updatedAt: Date())
            interactor.addEnvelope(envelope: envelope) { error in
                if error == nil { DispatchQueue.main.async { onCreated?(envelope) } }
                done(error)
            }
        }
    }

    private func delete() {
        guard let existing else { return }
        interactor.removeEnvelope(envelopeId: existing.id) { error in
            DispatchQueue.main.async {
                if let error {
                    // Show it here: the main alert sits under this sheet.
                    errorMessage = error.localizedDescription
                    interactor.errorMessage = nil
                } else { dismiss() }
            }
        }
    }
}

// MARK: - Envelope detail

struct EnvelopeDetailSheet: View {
    @EnvironmentObject private var interactor: HomeInteractor
    @Environment(\.dismiss) private var dismiss
    let envelopeId: String

    @State private var period: PeriodChoice = .month
    @State private var editing = false
    @State private var editingEntry: TransactionModel?

    enum PeriodChoice: CaseIterable { case month, allTime
        var title: LocalizedStringKey { self == .month ? "This month" : "All time" }
    }

    private var envelope: Envelope? { interactor.listEnvelopes.first { $0.id == envelopeId } }
    private var entryPeriod: EntryPeriod { period == .month ? .month(Date()) : .allTime }
    private var entries: [TransactionModel] { interactor.entries(forEnvelopeId: envelopeId, period: entryPeriod) }
    private var spent: Decimal { interactor.spent(forEnvelopeId: envelopeId, period: entryPeriod) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let envelope {
                    VStack(alignment: .leading, spacing: KSpace.l) {
                        HStack(spacing: KSpace.s) {
                            EnvelopeBadge(icon: envelope.icon, id: envelope.id, size: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(envelope.name).font(KFont.screenTitle).foregroundStyle(KColor.label)
                                Text(KeepiFormat.currency(spent)).font(KFont.title3.monospacedDigit()).foregroundStyle(KColor.labelSecondary)
                            }
                        }
                        if let budget = envelope.monthlyBudget, budget > 0, period == .month {
                            VStack(alignment: .leading, spacing: 6) {
                                KProgressBar(value: NSDecimalNumber(decimal: spent).doubleValue / NSDecimalNumber(decimal: budget).doubleValue)
                                Text(String(localized: "\(KeepiFormat.currency(spent)) of \(KeepiFormat.currency(budget)) this month"))
                                    .font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                            }
                            .kCard()
                        }
                        HStack(spacing: KSpace.xs) {
                            ForEach(PeriodChoice.allCases, id: \.self) { p in
                                KChip(title: p.title, isSelected: period == p) { period = p }
                            }
                        }
                        if entries.isEmpty {
                            KStateView(kind: .empty(.emptyJournal), title: "No entries here yet", message: "Entries you file in this envelope will show up here.")
                        } else {
                            LazyVStack(spacing: KSpace.xs) {
                                ForEach(entries) { entry in
                                    Button { editingEntry = entry } label: {
                                        EntryRow(entry: entry, envelopeName: envelope.name, showsDate: true)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(KSpace.screen)
                    .kReadableWidth()
                } else {
                    KStateView(kind: .empty(.emptyJournal), title: "This envelope was deleted").padding(KSpace.screen)
                }
            }
            .kScreenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    if envelope != nil { Button("Edit") { editing = true } }
                }
            }
            .sheet(isPresented: $editing) {
                if let envelope { EnvelopeEditorView(existing: envelope).environmentObject(interactor) }
            }
            .sheet(item: $editingEntry) { entry in
                EntryEditorView(existing: entry).environmentObject(interactor)
            }
        }
        .tint(KColor.primary)
    }
}
