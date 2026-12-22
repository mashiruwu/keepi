import SwiftUI
import WidgetKit

struct KeepiDailyEntry: TimelineEntry {
    let date: Date
    let totalSpent: Double
    let entryCount: Int
    let pendingReflectionCount: Int
    let streak: Int
    let week: [Bool]
    let entries: [KeepiWidgetEntry]
}

struct KeepiWidgetEntry: Codable, Identifiable {
    let id: String
    let title: String
    let value: Double
    let date: Date
}

struct KeepiDailyProvider: TimelineProvider {
    func placeholder(in context: Context) -> KeepiDailyEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (KeepiDailyEntry) -> Void) {
        completion(context.isPreview ? .sample : currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<KeepiDailyEntry>) -> Void) {
        let now = Date()
        let regular = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime) ?? regular
        completion(Timeline(entries: [currentEntry()], policy: .after(min(regular, midnight))))
    }

    private func currentEntry() -> KeepiDailyEntry {
        let defaults = UserDefaults(suiteName: "group.candidohdiego.Keepi") ?? .standard
        let updatedAt = defaults.object(forKey: "dailyWidget.updatedAt") as? Date
        let isToday = updatedAt.map(Calendar.current.isDateInToday) ?? false
        let isYesterday = updatedAt.map(Calendar.current.isDateInYesterday) ?? false
        var week = (defaults.array(forKey: "dailyWidget.week") as? [Bool]) ?? []
        // Slide the 7-day trail by the days since the app last wrote it.
        if let updatedAt, week.count == 7 {
            let calendar = Calendar.current
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: updatedAt), to: calendar.startOfDay(for: Date())).day ?? 0
            if days >= 7 { week = Array(repeating: false, count: 7) }
            else if days > 0 { week = Array(week.dropFirst(days)) + Array(repeating: false, count: days) }
        }
        let storedStreak = defaults.integer(forKey: "dailyWidget.streak")
        return KeepiDailyEntry(
            date: Date(),
            totalSpent: isToday ? defaults.double(forKey: "dailyWidget.totalSpent") : 0,
            entryCount: isToday ? defaults.integer(forKey: "dailyWidget.entryCount") : 0,
            pendingReflectionCount: defaults.integer(forKey: "dailyWidget.pendingReflectionCount"),
            streak: (isToday || isYesterday) ? storedStreak : 0,
            week: week.count == 7 ? week : Array(repeating: false, count: 7),
            entries: isToday ? loadEntries(from: defaults) : []
        )
    }

    private func loadEntries(from defaults: UserDefaults) -> [KeepiWidgetEntry] {
        guard let data = defaults.data(forKey: "dailyWidget.entries"),
              let entries = try? JSONDecoder().decode([KeepiWidgetEntry].self, from: data) else { return [] }
        return entries.sorted { $0.date > $1.date }
    }
}

extension KeepiDailyEntry {
    static let sample = KeepiDailyEntry(
        date: Date(), totalSpent: 28.30, entryCount: 2, pendingReflectionCount: 1, streak: 5,
        week: [true, true, false, true, true, true, true],
        entries: [
            KeepiWidgetEntry(id: "1", title: String(localized: "Morning coffee"), value: 4.50, date: Date()),
            KeepiWidgetEntry(id: "2", title: String(localized: "Farmers market"), value: 23.80, date: Date())
        ]
    )
}

// MARK: - Palette (mirrors the app tokens)

private enum WColor {
    static let primary = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.37, green: 0.83, blue: 0.60, alpha: 1) : UIColor(red: 0.055, green: 0.467, blue: 0.318, alpha: 1) })
    static let onPrimary = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.04, green: 0.10, blue: 0.07, alpha: 1) : .white })
    static let background = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.10, green: 0.12, blue: 0.11, alpha: 1) : .white })
    static let soft = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.13, green: 0.16, blue: 0.14, alpha: 1) : UIColor(red: 0.94, green: 0.95, blue: 0.93, alpha: 1) })
    static let flame = Color(red: 0.90, green: 0.49, blue: 0.09)
}

private enum WidgetFormat {
    static func currency(_ value: Double) -> String {
        value.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
}

// MARK: - Views

struct KeepiWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: KeepiDailyEntry

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .systemMedium: medium
        default: small
        }
    }

    private var addButton: some View {
        Link(destination: URL(string: "keepi://add")!) {
            Image(systemName: "plus")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(WColor.onPrimary)
                .frame(width: 34, height: 34)
                .background(WColor.primary, in: Circle())
        }
        .accessibilityLabel(Text("Log a purchase"))
    }

    private var streakBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill").foregroundStyle(entry.streak > 0 ? WColor.flame : .secondary)
            Text("\(entry.streak)").font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Streak: \(entry.streak) days"))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                streakBadge
                Spacer()
                addButton
            }
            Spacer(minLength: 0)
            Text("Spent today").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.secondary)
            Text(WidgetFormat.currency(entry.totalSpent))
                .font(.system(.title2, design: .rounded).weight(.heavy)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(entry.pendingReflectionCount > 0 ? String(localized: "\(entry.pendingReflectionCount) to reflect") : String(localized: "\(entry.entryCount) entries"))
                .font(.system(.caption2, design: .rounded).weight(.semibold))
                .foregroundStyle(entry.pendingReflectionCount > 0 ? WColor.primary : .secondary)
        }
        .containerBackground(WColor.background, for: .widget)
        .widgetURL(URL(string: entry.pendingReflectionCount > 0 ? "keepi://reflect" : "keepi://today"))
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                streakBadge
                Spacer(minLength: 0)
                Text("Spent today").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.secondary)
                Text(WidgetFormat.currency(entry.totalSpent))
                    .font(.system(.title2, design: .rounded).weight(.heavy)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 4) {
                    ForEach(Array(entry.week.enumerated()), id: \.offset) { _, on in
                        Circle().fill(on ? WColor.primary : WColor.soft).frame(width: 9, height: 9)
                    }
                }
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Today").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(.secondary)
                    Spacer()
                    addButton
                }
                if entry.entries.isEmpty {
                    Spacer(minLength: 0)
                    Text("Nothing logged yet").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                } else {
                    ForEach(entry.entries.prefix(3)) { item in
                        HStack {
                            Text(item.title).font(.system(.caption, design: .rounded).weight(.semibold)).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(WidgetFormat.currency(item.value)).font(.system(.caption, design: .rounded).weight(.bold)).monospacedDigit().lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(10)
            .background(WColor.soft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .containerBackground(WColor.background, for: .widget)
        .widgetURL(URL(string: "keepi://today"))
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "flame.fill").font(.system(size: 14, weight: .bold))
                Text("\(entry.streak)").font(.system(.title3, design: .rounded).weight(.heavy)).monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Streak: \(entry.streak) days"))
        .widgetURL(URL(string: "keepi://add"))
        .containerBackground(.clear, for: .widget)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("Keepi", systemImage: "flame.fill").font(.system(.caption2, design: .rounded).weight(.bold))
            Text(WidgetFormat.currency(entry.totalSpent)).font(.system(.headline, design: .rounded).weight(.heavy)).monospacedDigit()
            Text(entry.pendingReflectionCount > 0 ? String(localized: "\(entry.pendingReflectionCount) to reflect") : String(localized: "\(entry.streak)-day streak"))
                .font(.system(.caption2, design: .rounded))
        }
        .widgetURL(URL(string: "keepi://add"))
        .containerBackground(.clear, for: .widget)
    }

    private var inline: some View {
        Text("🔥 \(entry.streak) · \(WidgetFormat.currency(entry.totalSpent))")
            .containerBackground(.clear, for: .widget)
    }
}

struct keepiWidget: Widget {
    let kind = "KeepiDailyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: KeepiDailyProvider()) { entry in
            KeepiWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Keepi Today")
        .description("Today's spending, your streak and a quick way to log.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

#Preview(as: .systemSmall) { keepiWidget() } timeline: { KeepiDailyEntry.sample }
#Preview(as: .systemMedium) { keepiWidget() } timeline: { KeepiDailyEntry.sample }
