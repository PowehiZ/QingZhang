import Foundation

enum SeedData {
    static func document() -> LedgerDocument {
        var document = LedgerDocument()
        document.settings = LedgerSettings()

        document.accounts = [
            LedgerAccount(name: "现金", emoji: "💵", colorHex: "#29D6A3", initialMinor: 0, sortIndex: 0),
            LedgerAccount(name: "微信", emoji: "💚", colorHex: "#3ECF6F", initialMinor: 0, sortIndex: 1),
            LedgerAccount(name: "支付宝", emoji: "💙", colorHex: "#3B82F6", initialMinor: 0, sortIndex: 2),
            LedgerAccount(name: "银行卡", emoji: "💳", colorHex: "#8B5CF6", initialMinor: 0, sortIndex: 3)
        ]

        let expenseSeed: [(String, String, String)] = [
            ("餐饮", "🍜", "#FF8A5B"),
            ("交通", "🚇", "#5B8DEF"),
            ("购物", "🛍️", "#E879F9"),
            ("居住", "🏠", "#F5B942"),
            ("娱乐", "🎮", "#A78BFA"),
            ("医疗", "💊", "#F87171"),
            ("学习", "📚", "#38BDF8"),
            ("人情", "🎁", "#FB7185"),
            ("其他", "✨", "#94A3B8")
        ]
        let incomeSeed: [(String, String, String)] = [
            ("工资", "💰", "#29D6A3"),
            ("奖金", "🎉", "#F5B942"),
            ("理财", "📈", "#5B8DEF"),
            ("其他", "💫", "#94A3B8")
        ]

        let expenseCategories = LedgerCategory.defaults(kind: .expense, names: expenseSeed)
        let incomeCategories = LedgerCategory.defaults(kind: .income, names: incomeSeed)
        document.categories = expenseCategories + incomeCategories

        if let food = expenseCategories.first {
            document.budgets = [
                LedgerBudget(categoryID: nil, amountMinor: 600_000),
                LedgerBudget(categoryID: food.id, amountMinor: 200_000)
            ]
        }

        return document
    }
}

enum DemoData {
    static func document() -> LedgerDocument {
        var document = SeedData.document()
        let accounts = document.accounts
        let expense = document.categories.filter { $0.kind == .expense }
        let income = document.categories.filter { $0.kind == .income }
        guard let cash = accounts.first, let wechat = accounts.dropFirst().first else { return document }

        let calendar = Calendar.current
        let now = Date()
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now

        func day(_ offset: Int, _ hour: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            return calendar.date(bySettingHour: hour, minute: 20, second: 0, of: base) ?? base
        }

        func add(_ kind: EntryKind, _ amount: Int64, _ category: LedgerCategory?, _ account: LedgerAccount, _ offset: Int, _ hour: Int, _ note: String) {
            guard offset < calendar.component(.day, from: now) else { return }
            document.entries.append(
                LedgerEntry(
                    kind: kind,
                    amountMinor: amount,
                    categoryID: category?.id,
                    accountID: account.id,
                    date: day(offset, hour),
                    note: note
                )
            )
        }

        func category(_ name: String, _ kind: EntryKind) -> LedgerCategory? {
            let pool = kind == .expense ? expense : income
            return pool.first { $0.name == name } ?? pool.first
        }

        add(.income, 860_000, category("工资", .income), cash, 0, 9, "十一月工资")
        add(.expense, 4_500, category("餐饮", .expense), wechat, 0, 12, "楼下牛肉面")
        add(.expense, 1_280, category("交通", .expense), wechat, 0, 8, "地铁")
        add(.expense, 32_800, category("购物", .expense), cash, 1, 20, "外套")
        add(.expense, 2_600, category("餐饮", .expense), wechat, 1, 19, "奶茶两杯")
        add(.expense, 120_000, category("居住", .expense), cash, 2, 10, "房租")
        add(.expense, 6_800, category("娱乐", .expense), wechat, 2, 21, "电影票")
        add(.expense, 1_500, category("交通", .expense), cash, 3, 8, "打车")
        add(.expense, 8_900, category("餐饮", .expense), wechat, 3, 18, "火锅")
        add(.expense, 4_990, category("学习", .expense), wechat, 4, 15, "技术书")
        add(.expense, 5_200, category("餐饮", .expense), cash, 5, 12, "公司楼下")
        add(.expense, 19_900, category("医疗", .expense), cash, 6, 11, "体检")
        add(.expense, 3_000, category("交通", .expense), wechat, 7, 9, "公交充值")
        add(.expense, 66_000, category("购物", .expense), cash, 8, 16, "耳机")
        add(.expense, 2_400, category("餐饮", .expense), wechat, 9, 13, "便利蜂")
        add(.expense, 15_000, category("人情", .expense), wechat, 10, 19, "朋友生日")
        add(.expense, 7_800, category("餐饮", .expense), cash, 11, 20, "烧烤")
        add(.expense, 2_000, category("交通", .expense), wechat, 12, 8, "地铁")
        add(.expense, 12_900, category("娱乐", .expense), cash, 13, 21, "演出")
        add(.expense, 5_600, category("餐饮", .expense), wechat, 14, 12, "轻食")
        add(.income, 50_000, category("理财", .income), wechat, 15, 10, "基金分红")
        add(.expense, 9_900, category("购物", .expense), cash, 16, 15, "衬衫")
        add(.expense, 3_300, category("餐饮", .expense), wechat, 17, 18, "面馆")
        add(.expense, 45_000, category("居住", .expense), cash, 18, 9, "水电费")
        add(.expense, 1_800, category("交通", .expense), wechat, 19, 8, "共享单车")

        document.entries.sort { $0.date > $1.date }
        return document
    }
}
