import Foundation
import UserNotifications

// MARK: - Streaks and the daily look-back (pure logic, unit-tested)

enum HabitEngine {
    /// A day "counts" when the person logged any entry or marked it as a no-spend day.
    /// The streak is the run of counted days ending today, or ending yesterday when
    /// today has nothing yet (so the streak isn't shown as broken before the day ends).
    static func currentStreak(entryDates: [Date], noSpendDays: Set<String>, now: Date = Date(), calendar: Calendar = .current) -> Int {
        let counted = countedDays(entryDates: entryDates, noSpendDays: noSpendDays, calendar: calendar)
        var day = calendar.startOfDay(for: now)
        if !counted.contains(dayKey(day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while counted.contains(dayKey(day, calendar: calendar)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    static func bestStreak(entryDates: [Date], noSpendDays: Set<String>, calendar: Calendar = .current) -> Int {
        let days = countedDays(entryDates: entryDates, noSpendDays: noSpendDays, calendar: calendar)
            .compactMap { date(fromKey: $0, calendar: calendar) }
            .sorted()
        var best = 0, run = 0
        var previous: Date?
        for day in days {
            if let previous, calendar.dateComponents([.day], from: previous, to: day).day == 1 {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }

    /// Seven booleans, oldest → today.
    static func lastSevenDays(entryDates: [Date], noSpendDays: Set<String>, now: Date = Date(), calendar: Calendar = .current) -> [Bool] {
        let counted = countedDays(entryDates: entryDates, noSpendDays: noSpendDays, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().map { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return false }
            return counted.contains(dayKey(day, calendar: calendar))
        }
    }

    static func hasActivity(on date: Date, entryDates: [Date], noSpendDays: Set<String>, calendar: Calendar = .current) -> Bool {
        countedDays(entryDates: entryDates, noSpendDays: noSpendDays, calendar: calendar).contains(dayKey(date, calendar: calendar))
    }

    /// Purchases from 2–7 days ago that were reflected on but never re-rated:
    /// "Still worth it?" captures real regret rather than the in-the-moment feeling.
    static func lookBackCandidates(_ entries: [TransactionModel], skipped: Set<String>, now: Date = Date(), calendar: Calendar = .current, limit: Int = 3) -> [TransactionModel] {
        let today = calendar.startOfDay(for: now)
        guard let newest = calendar.date(byAdding: .day, value: -1, to: today),
              let oldest = calendar.date(byAdding: .day, value: -7, to: today) else { return [] }
        return entries
            .filter { $0.type == .expense && $0.reflectionCompleted && $0.worthIt == nil && $0.date < newest && $0.date >= oldest && !skipped.contains($0.id) }
            .sorted { $0.spendingAmount > $1.spendingAmount }
            .prefix(limit)
            .map { $0 }
    }

    /// Days that count as "showing up": entries logged by hand, never imported
    /// statement rows (they keep their old dates) or future-dated entries.
    static func activityDates(_ entries: [TransactionModel], now: Date = Date()) -> [Date] {
        entries.filter { $0.importMetadata == nil && $0.date <= now }.map(\.date)
    }

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(fromKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    private static func countedDays(entryDates: [Date], noSpendDays: Set<String>, calendar: Calendar) -> Set<String> {
        Set(entryDates.map { dayKey($0, calendar: calendar) }).union(noSpendDays)
    }
}

// MARK: - Local habit state (no-spend days, skipped look-backs)

final class HabitStore: ObservableObject {
    static let shared = HabitStore()

    @Published private(set) var noSpendDays: Set<String>
    @Published private(set) var skippedLookBacks: Set<String>

    private let defaults: UserDefaults
    private let noSpendKey = "habit.noSpendDays"
    private let skippedKey = "habit.skippedLookBacks"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        noSpendDays = Set(defaults.stringArray(forKey: noSpendKey) ?? [])
        skippedLookBacks = Set(defaults.stringArray(forKey: skippedKey) ?? [])
    }

    func toggleNoSpend(on date: Date = Date()) {
        let key = HabitEngine.dayKey(date)
        if noSpendDays.contains(key) { noSpendDays.remove(key) } else { noSpendDays.insert(key) }
        defaults.set(Array(noSpendDays), forKey: noSpendKey)
    }

    func isNoSpend(_ date: Date = Date()) -> Bool {
        noSpendDays.contains(HabitEngine.dayKey(date))
    }

    func skipLookBack(id: String) {
        skippedLookBacks.insert(id)
        // Keep the list small: ids older than the look-back window no longer matter.
        if skippedLookBacks.count > 200 { skippedLookBacks = Set(skippedLookBacks.suffix(100)) }
        defaults.set(Array(skippedLookBacks), forKey: skippedKey)
    }

    func clear() {
        noSpendDays = []
        skippedLookBacks = []
        defaults.removeObject(forKey: noSpendKey)
        defaults.removeObject(forKey: skippedKey)
    }
}

// MARK: - Daily reminder

final class ReminderManager: ObservableObject {
    static let shared = ReminderManager()
    static let identifier = "keepi.daily.reminder"

    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "reminder.enabled") }
    }
    @Published var time: Date {
        didSet { UserDefaults.standard.set(time.timeIntervalSince1970, forKey: "reminder.time") }
    }

    private init() {
        isEnabled = UserDefaults.standard.bool(forKey: "reminder.enabled")
        let stored = UserDefaults.standard.double(forKey: "reminder.time")
        time = stored > 0
            ? Date(timeIntervalSince1970: stored)
            : (Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: Date()) ?? Date())
    }

    /// Asks for permission if needed, then schedules. Returns false when the person declined.
    @MainActor
    func enable(at time: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else {
            isEnabled = false
            return false
        }
        self.time = time
        isEnabled = true
        reschedule()
        return true
    }

    func disable() {
        isEnabled = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.identifier])
    }

    func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        guard isEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "How did today's spending feel?")
        content.body = String(localized: "Take 10 seconds to log it — or mark a no-spend day.")
        content.sound = .default
        content.userInfo = ["deeplink": "keepi://add"]
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }
}

// MARK: - CSV export

enum CSVExporter {
    static func csv(for entries: [TransactionModel], envelopeName: (String) -> String) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime]
        var lines = ["date,title,amount,type,envelope,feeling,intent,worth_it,reflected,note"]
        for e in entries.sorted(by: { $0.date < $1.date }) {
            let amount = NSDecimalNumber(decimal: e.value).stringValue
            let row: [String] = [
                iso.string(from: e.date),
                e.name,
                amount,
                e.type.rawValue,
                envelopeName(e.envelopeId),
                e.type == .expense && e.reflectionCompleted ? "\(e.feeling)" : "",
                e.spendingIntent?.rawValue ?? "",
                e.worthIt.map { $0 ? "yes" : "no" } ?? "",
                e.reflectionCompleted ? "yes" : "no",
                e.journalEntry
            ]
            lines.append(row.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func escape(_ field: String) -> String {
        var value = field
        // Neutralise spreadsheet formula injection.
        if let first = value.first, "=+-@".contains(first), Double(value) == nil { value = "'" + value }
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    static func writeTemporaryFile(_ csv: String, now: Date = Date()) throws -> URL {
        let name = "Keepi-\(HabitEngine.dayKey(now)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try csv.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }
}

// MARK: - Pattern sentences (insights)

struct SpendingPattern: Identifiable, Equatable {
    let id: String
    let text: String
    let symbol: String
}

enum PatternEngine {
    static let minimumEntries = 5

    static func patterns(for entries: [TransactionModel], envelopeName: (String) -> String) -> [SpendingPattern] {
        let expenses = entries.filter { $0.type == .expense && $0.reflectionCompleted }
        guard expenses.count >= minimumEntries else { return [] }
        var result: [SpendingPattern] = []

        // 1. Impulsive purchases that turned out to be regretted.
        let impulsive = expenses.filter { $0.spendingIntent == .impulsive && $0.worthIt != nil }
        if impulsive.count >= 2 {
            let pct = percent(impulsive.filter { $0.worthIt == false }.count, of: impulsive.count)
            if pct >= 40 {
                result.append(SpendingPattern(id: "impulse-regret", text: String(localized: "\(pct)% of your impulsive purchases weren't worth it."), symbol: "bolt.fill"))
            }
        }

        // 2. The feeling with the highest total spend.
        var byFeeling: [FeelingKind: Decimal] = [:]
        for e in expenses { byFeeling[e.feelingKind, default: 0] += e.spendingAmount }
        if let top = byFeeling.max(by: { $0.value < $1.value })?.key, byFeeling.count > 1 {
            result.append(SpendingPattern(id: "top-feeling", text: String(localized: "You spend the most when you feel \(top.name)."), symbol: "face.smiling"))
        }

        // 3. Envelope where regret concentrates.
        let regretted = expenses.filter(\.isRegretted)
        if regretted.count >= 2 {
            let counts = Dictionary(grouping: regretted, by: \.envelopeId).mapValues(\.count)
            if let top = counts.max(by: { $0.value < $1.value }), percent(top.value, of: regretted.count) >= 50, !top.key.isEmpty {
                result.append(SpendingPattern(id: "regret-envelope", text: String(localized: "Most purchases you regret happen in \(envelopeName(top.key))."), symbol: "envelope.fill"))
            }
        }

        // 4. Planned purchases feel better.
        let planned = expenses.filter { $0.spendingIntent == .planned }
        if planned.count >= 3 {
            let pct = percent(planned.filter { !$0.isRegretted }.count, of: planned.count)
            if pct >= 70 {
                result.append(SpendingPattern(id: "planned-good", text: String(localized: "\(pct)% of your planned purchases were worth it."), symbol: "checkmark.seal.fill"))
            }
        }

        // 5. Fallback: overall worth-it share.
        if result.isEmpty {
            let pct = percent(expenses.filter { !$0.isRegretted }.count, of: expenses.count)
            result.append(SpendingPattern(id: "worth-it", text: String(localized: "\(pct)% of your reflected purchases felt worth it."), symbol: "heart.fill"))
        }
        return result
    }

    private static func percent(_ part: Int, of total: Int) -> Int {
        guard total > 0 else { return 0 }
        return Int((Double(part) / Double(total) * 100).rounded())
    }
}
