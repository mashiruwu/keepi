import XCTest
import StoreKit
@testable import Keepi

final class HabitEngineTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }
    private func day(_ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!
    }

    func testStreakCountsConsecutiveDaysEndingToday() {
        let dates = [day(20), day(21), day(22, hour: 8)]
        XCTAssertEqual(HabitEngine.currentStreak(entryDates: dates, noSpendDays: [], now: day(22), calendar: calendar), 3)
    }

    func testStreakIsKeptUntilTheDayEnds() {
        let dates = [day(20), day(21)]
        XCTAssertEqual(HabitEngine.currentStreak(entryDates: dates, noSpendDays: [], now: day(22), calendar: calendar), 2)
    }

    func testStreakBreaksAfterAMissedDay() {
        let dates = [day(18), day(19)]
        XCTAssertEqual(HabitEngine.currentStreak(entryDates: dates, noSpendDays: [], now: day(22), calendar: calendar), 0)
    }

    func testNoSpendDaysCountTowardTheStreak() {
        let noSpend: Set<String> = [HabitEngine.dayKey(day(21), calendar: calendar)]
        let dates = [day(20), day(22)]
        XCTAssertEqual(HabitEngine.currentStreak(entryDates: dates, noSpendDays: noSpend, now: day(22), calendar: calendar), 3)
    }

    func testBestStreak() {
        let dates = [day(1), day(2), day(3), day(10), day(11)]
        XCTAssertEqual(HabitEngine.bestStreak(entryDates: dates, noSpendDays: [], calendar: calendar), 3)
    }

    func testLastSevenDaysOldestFirst() {
        let week = HabitEngine.lastSevenDays(entryDates: [day(16), day(22)], noSpendDays: [], now: day(22), calendar: calendar)
        XCTAssertEqual(week, [true, false, false, false, false, false, true])
    }

    func testDayKeyRoundTrip() {
        let key = HabitEngine.dayKey(day(5), calendar: calendar)
        XCTAssertEqual(key, "2026-12-05")
        XCTAssertEqual(HabitEngine.date(fromKey: key, calendar: calendar), calendar.startOfDay(for: day(5)))
    }

    func testLookBackPicksUnratedExpensesFromTwoToSevenDaysAgo() {
        let entries = [
            entry("today", day(22)),
            entry("yesterday", day(21)),
            entry("three", day(19), value: 10),
            entry("six", day(16), value: 50),
            entry("old", day(10)),
            entry("rated", day(19), worthIt: true),
            entry("income", day(19), type: .income)
        ]
        let picks = HabitEngine.lookBackCandidates(entries, skipped: [], now: day(22), calendar: calendar)
        XCTAssertEqual(picks.map(\.id), ["six", "three"])
        let afterSkip = HabitEngine.lookBackCandidates(entries, skipped: ["six"], now: day(22), calendar: calendar)
        XCTAssertEqual(afterSkip.map(\.id), ["three"])
    }

    private func entry(_ id: String, _ date: Date, value: Decimal = 5, worthIt: Bool? = nil, type: TransactionType = .expense) -> TransactionModel {
        TransactionModel(id: id, name: id, value: value, date: date, worthIt: worthIt, type: type)
    }
}

final class FeelingSemanticsTests: XCTestCase {
    func testFeelingIndexesFollowTheFaces() {
        XCTAssertEqual(FeelingKind(index: 0), .sad)
        XCTAssertEqual(FeelingKind(index: 4), .great)
        XCTAssertEqual(FeelingKind(index: 99), .great)
        XCTAssertEqual(FeelingKind(index: -1), .sad)
    }

    func testRegretPrefersTheExplicitAnswer() {
        let happyButRegretted = TransactionModel(id: "1", name: "a", value: 1, feeling: 4, worthIt: false)
        let sadButWorthIt = TransactionModel(id: "2", name: "b", value: 1, feeling: 0, worthIt: true)
        let sadUnanswered = TransactionModel(id: "3", name: "c", value: 1, feeling: 0)
        let goodUnanswered = TransactionModel(id: "4", name: "d", value: 1, feeling: 3)
        let pending = TransactionModel(id: "5", name: "e", value: 1, feeling: 0, reflectionCompleted: false)
        XCTAssertTrue(happyButRegretted.isRegretted)
        XCTAssertFalse(sadButWorthIt.isRegretted)
        XCTAssertTrue(sadUnanswered.isRegretted)
        XCTAssertFalse(goodUnanswered.isRegretted)
        XCTAssertFalse(pending.isRegretted)
    }

    func testLegacyEnvelopeIconsMapToSymbols() {
        XCTAssertEqual(EnvelopeIcon.symbol(for: "img5"), "car.fill")
        XCTAssertEqual(EnvelopeIcon.symbol(for: "cart.fill"), "cart.fill")
        XCTAssertEqual(EnvelopeIcon.symbol(for: ""), "tray.fill")
        XCTAssertEqual(EnvelopeIcon.symbol(for: "not-a-symbol"), "tray.fill")
    }
}

final class PatternEngineTests: XCTestCase {
    func testNeedsEnoughReflections() {
        let few = (0..<4).map { TransactionModel(id: "\($0)", name: "x", value: 5, feeling: 2) }
        XCTAssertTrue(PatternEngine.patterns(for: few) { $0 }.isEmpty)
    }

    func testImpulseRegretPattern() {
        var entries: [TransactionModel] = []
        for i in 0..<4 {
            entries.append(TransactionModel(id: "i\(i)", name: "x", value: 10, envelopeId: "fun", feeling: 1, worthIt: i < 3 ? false : true, spendingIntent: .impulsive))
        }
        entries.append(TransactionModel(id: "p", name: "y", value: 5, envelopeId: "food", feeling: 4, worthIt: true, spendingIntent: .planned))
        let patterns = PatternEngine.patterns(for: entries) { $0 == "fun" ? "Fun" : $0 }
        XCTAssertTrue(patterns.contains { $0.id == "impulse-regret" && $0.text.contains("75") })
        XCTAssertTrue(patterns.contains { $0.id == "regret-envelope" && $0.text.contains("Fun") })
    }

    /// The sentence and the "Impulsive" tile show the same share: unanswered purchases count by their feeling.
    func testImpulseRegretCountsUnansweredPurchases() {
        var entries = (0..<4).map { TransactionModel(id: "no\($0)", name: "x", value: 10, feeling: 1, worthIt: false, spendingIntent: .impulsive) }
        entries.append(TransactionModel(id: "good", name: "y", value: 5, feeling: 4, spendingIntent: .impulsive))
        let patterns = PatternEngine.patterns(for: entries) { $0 }
        XCTAssertTrue(patterns.contains { $0.id == "impulse-regret" && $0.text.contains("80") })
    }

    func testIgnoresIncomeAndPendingEntries() {
        var entries = (0..<5).map { TransactionModel(id: "inc\($0)", name: "x", value: 5, type: .income) }
        entries += (0..<5).map { TransactionModel(id: "p\($0)", name: "x", value: 5, reflectionCompleted: false) }
        XCTAssertTrue(PatternEngine.patterns(for: entries) { $0 }.isEmpty)
    }
}

final class CSVExporterTests: XCTestCase {
    func testEscapesCommasQuotesAndFormulas() {
        XCTAssertEqual(CSVExporter.escape("plain"), "plain")
        XCTAssertEqual(CSVExporter.escape("a,b"), "\"a,b\"")
        XCTAssertEqual(CSVExporter.escape("say \"hi\""), "\"say \"\"hi\"\"\"")
        XCTAssertEqual(CSVExporter.escape("=SUM(A1)"), "'=SUM(A1)")
        XCTAssertEqual(CSVExporter.escape("-12.5"), "-12.5")
    }

    func testExportHasHeaderAndOneRowPerEntry() {
        let entries = [
            TransactionModel(id: "1", name: "Coffee, large", value: 4.5, envelopeId: "e", feeling: 3, worthIt: true, spendingIntent: .planned, journalEntry: "ritual"),
            TransactionModel(id: "2", name: "Salary", value: 100, type: .income)
        ]
        let csv = CSVExporter.csv(for: entries) { $0 == "e" ? "Eating out" : "" }
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasPrefix("date,title,amount"))
        XCTAssertTrue(csv.contains("\"Coffee, large\",4.5,expense,Eating out,3,planned,yes,yes,ritual"))
    }
}

final class QuickLogQueueTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "keepi.tests.queue")
        defaults.removePersistentDomain(forName: "keepi.tests.queue")
    }

    func testEnqueueRemoveAndConvert() {
        let p = QueuedPurchase(id: "q1", title: "Tea", amount: 3.456, date: Date(), feeling: nil)
        QuickLogQueue.enqueue(p, defaults: defaults)
        XCTAssertEqual(QuickLogQueue.all(defaults: defaults), [p])
        let t = QuickLogQueue.makeTransaction(p)
        XCTAssertEqual(t.value, Decimal(string: "3.46"))
        XCTAssertFalse(t.reflectionCompleted)
        XCTAssertEqual(t.type, .expense)
        QuickLogQueue.remove(id: "q1", defaults: defaults)
        XCTAssertTrue(QuickLogQueue.all(defaults: defaults).isEmpty)
    }
}

final class PlanCopyTests: XCTestCase {
    func testMonthlyEquivalentRoundsDown() {
        XCTAssertEqual(PlanCopy.monthlyEquivalent(ofYearly: 24.99), Decimal(string: "2.08"))
    }

    func testSavingsPercent() {
        XCTAssertEqual(PlanCopy.savingsPercent(yearly: 24.99, monthly: 3.99), 47)
        XCTAssertNil(PlanCopy.savingsPercent(yearly: 60, monthly: 4.99))
        XCTAssertNil(PlanCopy.savingsPercent(yearly: 10, monthly: 0))
    }

    func testPeriodText() {
        XCTAssertEqual(PlanCopy.periodText(value: 7, unit: .day), String(localized: "1 week"))
        XCTAssertEqual(PlanCopy.periodText(value: 1, unit: .month), String(localized: "1 month"))
    }
}
