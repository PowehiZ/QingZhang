import XCTest
@testable import QingZhang

final class BillImporterTests: XCTestCase {
    func testImportsOwnCSVWithQuotedComma() {
        let document = SeedData.document()
        let csv = """
        日期,类型,金额,分类,账户,备注
        2026-11-01 12:30:00,支出,32.50,餐饮,微信,"午饭, 牛肉面"
        2026-11-02 08:00:00,收入,1000,工资,银行卡,工资
        """

        let result = BillImporter.parse(text: csv, document: document)
        XCTAssertEqual(result.entries.count, 2)
        XCTAssertEqual(result.entries[0].kind, .expense)
        XCTAssertEqual(result.entries[0].amountMinor, 3250)
        XCTAssertEqual(result.entries[0].note, "午饭, 牛肉面")
        XCTAssertEqual(result.entries[1].kind, .income)
        XCTAssertEqual(result.entries[1].amountMinor, 100_000)
        XCTAssertEqual(result.skipped, 0)
    }

    func testImportsAlipayStyleWithPreambleAndAutoCategory() {
        let document = SeedData.document()
        let csv = """
        支付宝交易记录明细查询
        账号:[demo@example.com]
        ----------------------------------
        交易号,商家订单号,交易创建时间,付款时间,交易来源地,类型,交易对方,商品名称,金额（元）,收/支,交易状态,服务费（元）,成功退款（元）,备注,资金状态
        2026110122001,SHOP1,2026-11-01 12:20:00,2026-11-01 12:30:05,其他,即时到账交易,星巴克,拿铁,35.00,支出,交易成功,0.00,0.00,,已支出
        2026110222002,SHOP2,2026-11-02 08:00:00,2026-11-02 08:00:10,其他,即时到账交易,公司,工资,8000.00,收入,交易成功,0.00,0.00,,已收入
        2026110322003,SHOP3,2026-11-03 09:00:00,2026-11-03 09:00:10,其他,即时到账交易,银行,转账,500.00,不计收支,交易成功,0.00,0.00,,不计收支
        """

        let result = BillImporter.parse(text: csv, document: document)
        XCTAssertEqual(result.entries.count, 2)
        XCTAssertEqual(result.skipped, 1)

        let expense = result.entries[0]
        XCTAssertEqual(expense.kind, .expense)
        XCTAssertEqual(expense.amountMinor, 3500)
        XCTAssertEqual(document.categories.first { $0.id == expense.categoryID }?.name, "餐饮")

        let expenseAccount = document.accounts.first { $0.id == expense.accountID }
        XCTAssertEqual(expenseAccount?.name, "支付宝")

        let income = result.entries[1]
        XCTAssertEqual(income.kind, .income)
        XCTAssertEqual(income.amountMinor, 800_000)
        XCTAssertEqual(document.categories.first { $0.id == income.categoryID }?.name, "工资")
        XCTAssertGreaterThanOrEqual(result.autoMatched, 2)
    }

    func testFallbackToOtherCategory() {
        let document = SeedData.document()
        let csv = """
        日期,类型,金额,备注
        2026-11-05 10:00:00,支出,12.00,某某不知名项目
        """
        let result = BillImporter.parse(text: csv, document: document)
        XCTAssertEqual(result.entries.count, 1)
        let categoryID = result.entries[0].categoryID
        XCTAssertEqual(document.categories.first { $0.id == categoryID }?.name, "其他")
        XCTAssertEqual(result.autoMatched, 0)
    }

    func testNoHeaderReturnsIssue() {
        let document = SeedData.document()
        let result = BillImporter.parse(text: "hello,world\n1,2", document: document)
        XCTAssertTrue(result.entries.isEmpty)
        XCTAssertFalse(result.issues.isEmpty)
    }

    func testCSVParserHandlesQuotesAndBOM() {
        let text = "\u{FEFF}a,b\n\"x,y\",\"he said \"\"hi\"\"\"\r\n"
        let rows = CSVParser.rows(from: text)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[1], ["x,y", "he said \"hi\""])
    }
}

final class AppearanceTests: XCTestCase {
    func testOldSettingsWithoutAppearanceStillDecode() throws {
        let json = #"{"bookName":"旧账本","currencySymbol":"¥","enableBiometricLock":true,"hapticsEnabled":false}"#
        let settings = try JSONDecoder().decode(LedgerSettings.self, from: Data(json.utf8))
        XCTAssertEqual(settings.bookName, "旧账本")
        XCTAssertTrue(settings.enableBiometricLock)
        XCTAssertFalse(settings.hapticsEnabled)
        XCTAssertEqual(settings.appearance, .system)
    }

    func testAppearanceRoundTrip() throws {
        var settings = LedgerSettings()
        settings.appearance = .dark
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(LedgerSettings.self, from: data)
        XCTAssertEqual(decoded.appearance, .dark)
    }
}

final class FlexibleMoneyTests: XCTestCase {
    func testParseFlexibleFormats() {
        XCTAssertEqual(Money.parseFlexible("¥1,234.56"), 123_456)
        XCTAssertEqual(Money.parseFlexible("￥ 35.00"), 3500)
        XCTAssertEqual(Money.parseFlexible("-35.00"), -3500)
        XCTAssertEqual(Money.parseFlexible("8000"), 800_000)
        XCTAssertNil(Money.parseFlexible("abc"))
    }
}

final class WidgetSnapshotTests: XCTestCase {
    func testRoundTripAndDerivedValues() throws {
        let snapshot = WidgetSnapshot(
            bookName: "测试账本",
            monthExpense: 1234,
            monthIncome: 5000,
            todayExpense: 100,
            budgetLimit: 10000,
            budgetSpent: 1234,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(snapshot)
        let decoded = try decoder.decode(WidgetSnapshot.self, from: data)

        XCTAssertEqual(decoded.bookName, "测试账本")
        XCTAssertEqual(decoded.monthExpense, 1234)
        XCTAssertEqual(decoded.budgetRemaining, 8766)
        XCTAssertEqual(decoded.balance, 3766)
        XCTAssertEqual(decoded.budgetProgress, 0.1234, accuracy: 0.0001)
    }
}
