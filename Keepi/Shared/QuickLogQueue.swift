import Foundation

/// Purchases logged from Siri, Shortcuts or the Action button before the app
/// has synced them. They are kept in the shared App Group and turned into
/// "reflect later" entries the next time Keepi is opened.
struct QueuedPurchase: Codable, Equatable, Identifiable {
    let id: String
    let title: String
    let amount: Decimal
    let date: Date
    let feeling: Int?
}

enum QuickLogQueue {
    private static let key = "quickLog.queue"
    static let didChange = Notification.Name("KeepiQuickLogQueueDidChange")

    static var defaults: UserDefaults {
        UserDefaults(suiteName: DailyWidgetDataStore.appGroupIdentifier) ?? .standard
    }

    static func enqueue(_ purchase: QueuedPurchase, defaults: UserDefaults = QuickLogQueue.defaults) {
        var items = all(defaults: defaults)
        items.append(purchase)
        defaults.set(try? JSONEncoder().encode(items), forKey: key)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    static func all(defaults: UserDefaults = QuickLogQueue.defaults) -> [QueuedPurchase] {
        guard let data = defaults.data(forKey: key),
              let items = try? JSONDecoder().decode([QueuedPurchase].self, from: data) else { return [] }
        return items
    }

    static func remove(id: String, defaults: UserDefaults = QuickLogQueue.defaults) {
        let items = all(defaults: defaults).filter { $0.id != id }
        defaults.set(try? JSONEncoder().encode(items), forKey: key)
    }

    static func clear(defaults: UserDefaults = QuickLogQueue.defaults) {
        defaults.removeObject(forKey: key)
    }

    static func makeTransaction(_ purchase: QueuedPurchase) -> TransactionModel {
        TransactionModel(
            id: purchase.id,
            name: purchase.title,
            value: Money.rounded(purchase.amount),
            feeling: purchase.feeling ?? 2,
            date: purchase.date,
            reflectionCompleted: purchase.feeling != nil,
            type: .expense
        )
    }
}
