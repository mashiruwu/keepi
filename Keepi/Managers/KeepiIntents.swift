import AppIntents
import Foundation

/// "Log a purchase" — works from Siri, Shortcuts, Spotlight and the Action button.
/// The purchase goes to a small queue in the App Group (no network needed) and
/// becomes a "reflect later" entry the next time Keepi opens.
struct LogPurchaseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log a purchase"
    static var description = IntentDescription("Quickly log what you spent. Reflect on how it felt later in Keepi.")

    @Parameter(title: "Amount", inclusiveRange: (0.01, 1_000_000))
    var amount: Double

    @Parameter(title: "What was it?", default: "")
    var title: String

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) for \(\.$title)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let purchase = QueuedPurchase(
            id: UUID().uuidString,
            title: cleanTitle.isEmpty ? String(localized: "Quick purchase") : cleanTitle,
            amount: Money.rounded(Decimal(amount)),
            date: Date(),
            feeling: nil
        )
        QuickLogQueue.enqueue(purchase)
        let formatted = KeepiFormat.currency(purchase.amount)
        return .result(dialog: IntentDialog(stringLiteral: String(localized: "Logged \(formatted). Reflect on it in Keepi when you're ready.")))
    }
}

/// Opens Keepi straight into the add-entry sheet.
struct OpenNewEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "New Keepi entry"
    static var description = IntentDescription("Open Keepi to add an entry.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .keepiOpenNewEntry, object: nil)
        return .result()
    }
}

extension Notification.Name {
    static let keepiOpenNewEntry = Notification.Name("KeepiOpenNewEntry")
}

struct KeepiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogPurchaseIntent(),
            phrases: [
                "Log a purchase in \(.applicationName)",
                "Log spending in \(.applicationName)",
                "Add an expense to \(.applicationName)"
            ],
            shortTitle: "Log a purchase",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: OpenNewEntryIntent(),
            phrases: [
                "New entry in \(.applicationName)",
                "Open \(.applicationName) journal"
            ],
            shortTitle: "New entry",
            systemImageName: "square.and.pencil"
        )
    }
}
