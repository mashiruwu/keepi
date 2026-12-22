import Foundation

/// Sample journal used with the `-mockData` launch argument (previews,
/// UI checks and App Store screenshots). Never touches Firebase.
enum MockData {
    static var launchArguments: [String] {
        #if DEBUG
        ProcessInfo.processInfo.arguments
        #else
        []
        #endif
    }

    static var isEnabled: Bool { launchArguments.contains("-mockData") }
    static var scene: String? {
        #if DEBUG
        guard isEnabled else { return nil }
        return UserDefaults.standard.string(forKey: "screenshotScene")
        #else
        return nil
        #endif
    }

    static func envelopes() -> [Envelope] {
        let now = Date()
        return [
            Envelope(id: "env-food", name: String(localized: "Groceries"), icon: "cart.fill", monthlyBudget: 450, createdAt: now, updatedAt: now),
            Envelope(id: "env-out", name: String(localized: "Eating out"), icon: "fork.knife", monthlyBudget: 180, createdAt: now, updatedAt: now),
            Envelope(id: "env-fun", name: String(localized: "Fun"), icon: "gamecontroller.fill", monthlyBudget: 120, createdAt: now, updatedAt: now),
            Envelope(id: "env-move", name: String(localized: "Transport"), icon: "bus.fill", monthlyBudget: 90, createdAt: now, updatedAt: now),
            Envelope(id: "env-style", name: String(localized: "Clothes"), icon: "tshirt.fill", monthlyBudget: 100, createdAt: now, updatedAt: now)
        ]
    }

    static func transactions(now: Date = Date(), calendar: Calendar = .current) -> [TransactionModel] {
        let today = calendar.startOfDay(for: now)
        func at(_ daysAgo: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        // Today's items use early hours so they're never in the future.
        let currentHour = calendar.component(.hour, from: now)
        let h1 = max(0, min(8, currentHour)), h2 = max(0, min(12, currentHour)), h3 = max(0, min(13, currentHour))

        var id = 0
        func make(_ name: String, _ value: Decimal, _ env: String, _ feeling: FeelingKind?, _ date: Date,
                  intent: SpendingIntent? = nil, worthIt: Bool? = nil, note: String = "", type: TransactionType = .expense) -> TransactionModel {
            id += 1
            return TransactionModel(id: "mock-\(id)", name: name, value: value, envelopeId: env,
                                    feeling: (feeling ?? .okay).rawValue, date: date,
                                    reflectionCompleted: feeling != nil || type != .expense,
                                    worthIt: worthIt, spendingIntent: intent, type: type, journalEntry: note)
        }

        let list: [TransactionModel] = [
            make(String(localized: "Morning coffee"), 4.50, "env-out", .good, at(0, h1, 10), intent: .planned, note: String(localized: "Little ritual before work.")),
            make(String(localized: "Farmers market"), 23.80, "env-food", .great, at(0, h2, 5), intent: .planned),
            make(String(localized: "Phone case"), 18.90, "env-style", nil, at(0, h3, 20), intent: .impulsive),
            make(String(localized: "Sushi with Ana"), 38.00, "env-out", .great, at(1, 20), intent: .planned, worthIt: true, note: String(localized: "Catching up — totally worth it.")),
            make(String(localized: "Bus pass"), 30.00, "env-move", .okay, at(1, 8), intent: .planned),
            make(String(localized: "Late-night snacks"), 12.40, "env-food", .uneasy, at(2, 23), intent: .impulsive, note: String(localized: "Bored and tired.")),
            make(String(localized: "Sneakers"), 89.00, "env-style", .good, at(3, 18), intent: .impulsive),
            make(String(localized: "Groceries"), 64.20, "env-food", .okay, at(3, 10), intent: .planned, worthIt: true),
            make(String(localized: "Game skin"), 9.99, "env-fun", .sad, at(4, 22), intent: .impulsive, worthIt: false, note: String(localized: "Felt stressed after a long day.")),
            make(String(localized: "Cinema"), 14.00, "env-fun", .great, at(5, 19), intent: .planned, worthIt: true),
            make(String(localized: "Takeout"), 21.50, "env-out", .uneasy, at(6, 21), intent: .impulsive, worthIt: false),
            make(String(localized: "Salary"), 2400, "", nil, at(6, 9), type: .income),
            make(String(localized: "Groceries"), 52.30, "env-food", .good, at(8, 11), intent: .planned, worthIt: true),
            make(String(localized: "Online sale"), 45.00, "env-style", .sad, at(9, 23), intent: .impulsive, worthIt: false, note: String(localized: "Scrolling at midnight.")),
            make(String(localized: "Concert"), 60.00, "env-fun", .great, at(11, 20), intent: .planned, worthIt: true),
            make(String(localized: "Taxi"), 16.00, "env-move", .uneasy, at(12, 23), intent: .impulsive, worthIt: false),
            make(String(localized: "Lunch"), 13.50, "env-out", .okay, at(13, 13), intent: .unsure, worthIt: true)
        ]
        return list.sorted { $0.date > $1.date }
    }
}
