import XCTest
@testable import QingZhang

final class MoneyTests: XCTestCase {
    func testParseBasic() {
        XCTAssertEqual(Money.parse("12.34"), 1234)
        XCTAssertEqual(Money.parse("12.3"), 1230)
        XCTAssertEqual(Money.parse("12"), 1200)
        XCTAssertEqual(Money.parse("0.05"), 5)
        XCTAssertEqual(Money.parse("0"), 0)
        XCTAssertEqual(Money.parse(".5"), 50)
        XCTAssertEqual(Money.parse("12."), 1200)
    }

    func testParseRejectsInvalid() {
        XCTAssertNil(Money.parse(""))
        XCTAssertNil(Money.parse("abc"))
        XCTAssertNil(Money.parse("12.345"))
        XCTAssertNil(Money.parse("1.2.3"))
        XCTAssertNil(Money.parse("-3"))
        XCTAssertNil(Money.parse("1234567890"))
        XCTAssertNil(Money.parse("12,34"))
    }

    func testFormat() {
        XCTAssertEqual(Money.format(0), "¥0.00")
        XCTAssertEqual(Money.format(5), "¥0.05")
        XCTAssertEqual(Money.format(123456), "¥1,234.56")
        XCTAssertEqual(Money.format(123456789), "¥1,234,567.89")
        XCTAssertEqual(Money.format(-5), "-¥0.05")
        XCTAssertEqual(Money.format(100000000), "¥1,000,000.00")
    }

    func testPlain() {
        XCTAssertEqual(Money.plain(1234), "12.34")
        XCTAssertEqual(Money.plain(5), "0.05")
        XCTAssertEqual(Money.plainInput(1234), "12.34")
        XCTAssertEqual(Money.plainInput(-1), "-0.01")
    }

    func testArithmetic() {
        let sum = Money(1999) + Money(1)
        XCTAssertEqual(sum.minorUnits, 2000)
        XCTAssertEqual((Money(5000) - Money(2000)).minorUnits, 3000)
    }
}

final class LedgerMathTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        calendar.locale = Locale(identifier: "zh_CN")
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return calendar.date(from: components)!
    }

    private let accountA = UUID()
    private let accountB = UUID()

    private func makeEntry(
        kind: EntryKind,
        amount: Int64,
        date: Date,
        category: UUID? = nil,
        account: UUID? = nil,
        target: UUID? = nil
    ) -> LedgerEntry {
        LedgerEntry(
            kind: kind,
            amountMinor: amount,
            categoryID: category,
            accountID: account ?? accountA,
            targetAccountID: target,
            date: date,
            note: ""
        )
    }

    func testMonthIntervalBoundaries() {
        let interval = LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar)
        XCTAssertEqual(interval.start, date(2026, 11, 1, 0))
        XCTAssertEqual(interval.end, date(2026, 12, 1, 0))
    }

    func testDayIntervalBoundaries() {
        let interval = LedgerMath.dayInterval(for: date(2026, 11, 15, 13), calendar: calendar)
        XCTAssertEqual(interval.start, date(2026, 11, 15, 0))
        XCTAssertEqual(interval.end, date(2026, 11, 16, 0))

        let inside = makeEntry(kind: .expense, amount: 100, date: date(2026, 11, 15, 23))
        let outside = makeEntry(kind: .expense, amount: 200, date: date(2026, 11, 16, 0))
        XCTAssertTrue(LedgerMath.contains(interval, inside.date))
        XCTAssertFalse(LedgerMath.contains(interval, outside.date))
    }

    func testSummaryExcludesTransfers() {
        let entries = [
            makeEntry(kind: .expense, amount: 1000, date: date(2026, 11, 2)),
            makeEntry(kind: .income, amount: 5000, date: date(2026, 11, 3)),
            makeEntry(kind: .transfer, amount: 3000, date: date(2026, 11, 4), target: accountB),
            makeEntry(kind: .expense, amount: 999, date: date(2026, 10, 30))
        ]
        let summary = LedgerMath.summary(entries: entries, in: LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar))
        XCTAssertEqual(summary.expense, 1000)
        XCTAssertEqual(summary.income, 5000)
    }

    func testGroupsByDaySortsDescending() {
        let entries = [
            makeEntry(kind: .expense, amount: 100, date: date(2026, 11, 2, 9)),
            makeEntry(kind: .expense, amount: 200, date: date(2026, 11, 2, 18)),
            makeEntry(kind: .expense, amount: 300, date: date(2026, 11, 5, 12))
        ]
        let groups = LedgerMath.groupsByDay(
            entries: entries,
            in: LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar),
            calendar: calendar
        )
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups.first?.entries.first?.amountMinor, 300)
        XCTAssertEqual(groups.last?.expenseMinor, 300)
    }

    func testCategoryTotalsFallsBackToUncategorized() {
        let food = LedgerCategory(name: "餐饮", emoji: "🍜", colorHex: "#FF8A5B", kind: .expense)
        let entries = [
            makeEntry(kind: .expense, amount: 500, date: date(2026, 11, 2), category: food.id),
            makeEntry(kind: .expense, amount: 700, date: date(2026, 11, 3), category: food.id),
            makeEntry(kind: .expense, amount: 100, date: date(2026, 11, 4))
        ]
        let totals = LedgerMath.categoryTotals(
            entries: entries,
            categories: [food],
            kind: .expense,
            interval: LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar)
        )
        XCTAssertEqual(totals.count, 2)
        XCTAssertEqual(totals.first?.name, "餐饮")
        XCTAssertEqual(totals.first?.minorUnits, 1200)
        XCTAssertEqual(totals.last?.name, "未分类")
    }

    func testDailyTotalsCoversWholeMonth() {
        let interval = LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar)
        let daily = LedgerMath.dailyTotals(
            entries: [makeEntry(kind: .expense, amount: 100, date: date(2026, 11, 5))],
            kind: .expense,
            interval: interval,
            calendar: calendar
        )
        XCTAssertEqual(daily.count, 30)
        XCTAssertEqual(daily[4].minorUnits, 100)
        XCTAssertEqual(daily.reduce(0) { $0 + $1.minorUnits }, 100)
    }

    func testAccountBalancesWithTransfer() {
        let accounts = [
            LedgerAccount(name: "现金", emoji: "💵", colorHex: "#29D6A3", initialMinor: 10_000),
            LedgerAccount(name: "微信", emoji: "💚", colorHex: "#3ECF6F", initialMinor: 0)
        ]
        let entries = [
            makeEntry(kind: .expense, amount: 1000, date: date(2026, 11, 2), account: accounts[0].id),
            makeEntry(kind: .income, amount: 2000, date: date(2026, 11, 3), account: accounts[1].id),
            makeEntry(kind: .transfer, amount: 500, date: date(2026, 11, 4), account: accounts[0].id, target: accounts[1].id)
        ]
        let balances = LedgerMath.accountBalances(accounts: accounts, entries: entries)
        XCTAssertEqual(balances[accounts[0].id], 8_500)
        XCTAssertEqual(balances[accounts[1].id], 2_500)
    }

    func testBudgetProgressClamps() {
        XCTAssertEqual(LedgerMath.budgetProgress(limit: 0, spent: 100), 0, accuracy: 0.0001)
        XCTAssertEqual(LedgerMath.budgetProgress(limit: 1000, spent: 500), 0.5, accuracy: 0.0001)
        XCTAssertEqual(LedgerMath.budgetProgress(limit: 1000, spent: 4000), 1.0, accuracy: 0.0001)
    }

    func testSpentOnlyCountsExpenseCategory() {
        let food = UUID()
        let entries = [
            makeEntry(kind: .expense, amount: 300, date: date(2026, 11, 2), category: food),
            makeEntry(kind: .income, amount: 300, date: date(2026, 11, 2), category: food)
        ]
        let spent = LedgerMath.spent(
            categoryID: food,
            entries: entries,
            interval: LedgerMath.monthInterval(for: date(2026, 11, 15), calendar: calendar)
        )
        XCTAssertEqual(spent, 300)
    }
}

final class CSVExportTests: XCTestCase {
    func testEscapeQuotesCommasAndNewlines() {
        XCTAssertEqual(CSVExport.escape("普通备注"), "普通备注")
        XCTAssertEqual(CSVExport.escape("a,b"), "\"a,b\"")
        XCTAssertEqual(CSVExport.escape("say \"hi\""), "\"say \"\"hi\"\"\"")
        XCTAssertEqual(CSVExport.escape("line1\nline2"), "\"line1\nline2\"")
    }

    func testCSVContainsHeaderAndRows() {
        let category = LedgerCategory(name: "餐饮", emoji: "🍜", colorHex: "#FF8A5B", kind: .expense)
        let account = LedgerAccount(name: "微信", emoji: "💚", colorHex: "#3ECF6F")
        let entry = LedgerEntry(
            kind: .expense,
            amountMinor: 1234,
            categoryID: category.id,
            accountID: account.id,
            targetAccountID: nil,
            date: Date(timeIntervalSince1970: 1_700_000_000),
            note: "火锅, 两人"
        )
        let csv = CSVExport.make(entries: [entry], categories: [category], accounts: [account])
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}日期,类型,金额,分类,账户,备注"))
        XCTAssertTrue(csv.contains("支出,12.34,餐饮,微信,\"火锅, 两人\""))
    }
}

final class PersistenceTests: XCTestCase {
    func testDocumentRoundTrip() throws {
        var document = SeedData.document()
        let account = try XCTUnwrap(document.accounts.first)
        document.entries = [
            LedgerEntry(
                kind: .expense,
                amountMinor: 4321,
                categoryID: nil,
                accountID: account.id,
                targetAccountID: nil,
                date: Date(timeIntervalSince1970: 1_700_000_000),
                note: "备份测试"
            )
        ]

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(document)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restored = try decoder.decode(LedgerDocument.self, from: data)

        XCTAssertEqual(restored.entries.count, 1)
        XCTAssertEqual(restored.entries.first?.amountMinor, 4321)
        XCTAssertEqual(restored.categories.count, document.categories.count)
        XCTAssertEqual(restored.settings.bookName, document.settings.bookName)
        XCTAssertEqual(restored.entries.first?.date.timeIntervalSince1970, 1_700_000_000)
    }

    @MainActor
    func testStorePersistsToDisk() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("qingzhang-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let store = LedgerStore(fileURL: url)
        let account = try XCTUnwrap(store.accounts().first)
        store.add(
            LedgerEntry(
                kind: .expense,
                amountMinor: 8888,
                categoryID: nil,
                accountID: account.id,
                targetAccountID: nil,
                date: Date(),
                note: "落盘测试"
            )
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))

        let reloaded = LedgerStore(fileURL: url)
        XCTAssertEqual(reloaded.document.entries.count, 1)
        XCTAssertEqual(reloaded.document.entries.first?.amountMinor, 8888)

        reloaded.clearAllEntries()
        let empty = LedgerStore(fileURL: url)
        XCTAssertTrue(empty.document.entries.isEmpty)
    }
}
