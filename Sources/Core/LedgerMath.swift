import Foundation

struct EntryDay: Identifiable {
    let day: Date
    let entries: [LedgerEntry]

    var id: Date { day }

    var expenseMinor: Int64 {
        entries.reduce(0) { $0 + ($1.kind == .expense ? $1.amountMinor : 0) }
    }

    var incomeMinor: Int64 {
        entries.reduce(0) { $0 + ($1.kind == .income ? $1.amountMinor : 0) }
    }
}

struct CategoryTotal: Identifiable {
    let categoryID: UUID?
    let name: String
    let emoji: String
    let colorHex: String
    let minorUnits: Int64

    var id: String { categoryID?.uuidString ?? "uncategorized" }
}

struct DailyTotal: Identifiable {
    let day: Date
    let minorUnits: Int64

    var id: Date { day }
    var yuan: Double { Double(minorUnits) / 100.0 }
}

enum LedgerMath {
    static func contains(_ interval: DateInterval, _ date: Date) -> Bool {
        date >= interval.start && date < interval.end
    }

    static func monthInterval(for date: Date, calendar: Calendar = .current) -> DateInterval {
        if let interval = calendar.dateInterval(of: .month, for: date) {
            return interval
        }
        let start = calendar.startOfDay(for: date)
        return DateInterval(start: start, duration: 24 * 60 * 60)
    }

    static func dayInterval(for date: Date, calendar: Calendar = .current) -> DateInterval {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(24 * 60 * 60)
        return DateInterval(start: start, end: end)
    }

    static func summary(entries: [LedgerEntry], in interval: DateInterval) -> (expense: Int64, income: Int64) {
        var expense: Int64 = 0
        var income: Int64 = 0
        for entry in entries where contains(interval, entry.date) {
            switch entry.kind {
            case .expense: expense += entry.amountMinor
            case .income: income += entry.amountMinor
            case .transfer: break
            }
        }
        return (expense, income)
    }

    static func entries(_ entries: [LedgerEntry], in interval: DateInterval) -> [LedgerEntry] {
        entries.filter { contains(interval, $0.date) }
    }

    static func groupsByDay(entries: [LedgerEntry], in interval: DateInterval, calendar: Calendar = .current) -> [EntryDay] {
        let filtered = entries.filter { contains(interval, $0.date) }
        let grouped = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.date) }
        return grouped
            .map { day, items in
                EntryDay(day: day, entries: items.sorted { $0.date > $1.date })
            }
            .sorted { $0.day > $1.day }
    }

    static func categoryTotals(
        entries: [LedgerEntry],
        categories: [LedgerCategory],
        kind: EntryKind,
        interval: DateInterval
    ) -> [CategoryTotal] {
        let filtered = entries.filter { contains(interval, $0.date) && $0.kind == kind }
        guard !filtered.isEmpty else { return [] }
        let lookup = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        var sums: [UUID?: Int64] = [:]
        for entry in filtered {
            let key = entry.categoryID
            sums[key, default: 0] += entry.amountMinor
        }
        let totals = sums.map { key, amount -> CategoryTotal in
            if let category = key.flatMap({ lookup[$0] }) {
                return CategoryTotal(
                    categoryID: category.id,
                    name: category.name,
                    emoji: category.emoji,
                    colorHex: category.colorHex,
                    minorUnits: amount
                )
            }
            return CategoryTotal(categoryID: key, name: "未分类", emoji: "❓", colorHex: "#8E8E93", minorUnits: amount)
        }
        return totals.sorted { $0.minorUnits > $1.minorUnits }
    }

    static func dailyTotals(
        entries: [LedgerEntry],
        kind: EntryKind,
        interval: DateInterval,
        calendar: Calendar = .current
    ) -> [DailyTotal] {
        var byDay: [Date: Int64] = [:]
        for entry in entries where contains(interval, entry.date) && entry.kind == kind {
            let day = calendar.startOfDay(for: entry.date)
            byDay[day, default: 0] += entry.amountMinor
        }
        var result: [DailyTotal] = []
        var cursor = calendar.startOfDay(for: interval.start)
        let end = interval.end
        while cursor < end {
            result.append(DailyTotal(day: cursor, minorUnits: byDay[cursor] ?? 0))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    static func accountBalances(accounts: [LedgerAccount], entries: [LedgerEntry]) -> [UUID: Int64] {
        var balances = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0.initialMinor) })
        for entry in entries {
            switch entry.kind {
            case .expense:
                balances[entry.accountID, default: 0] -= entry.amountMinor
            case .income:
                balances[entry.accountID, default: 0] += entry.amountMinor
            case .transfer:
                balances[entry.accountID, default: 0] -= entry.amountMinor
                if let target = entry.targetAccountID {
                    balances[target, default: 0] += entry.amountMinor
                }
            }
        }
        return balances
    }

    static func spent(categoryID: UUID, entries: [LedgerEntry], interval: DateInterval) -> Int64 {
        entries
            .filter { contains(interval, $0.date) && $0.kind == .expense && $0.categoryID == categoryID }
            .reduce(0) { $0 + $1.amountMinor }
    }

    static func totalExpense(entries: [LedgerEntry], interval: DateInterval) -> Int64 {
        entries
            .filter { contains(interval, $0.date) && $0.kind == .expense }
            .reduce(0) { $0 + $1.amountMinor }
    }

    static func budgetProgress(limit: Int64, spent: Int64) -> Double {
        guard limit > 0 else { return 0 }
        return min(max(Double(spent) / Double(limit), 0), 1)
    }
}
