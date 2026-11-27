import Foundation

enum CSVExport {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    /// 生成带 UTF-8 BOM 的 CSV，方便 Excel / Numbers 直接识别中文。
    static func make(entries: [LedgerEntry], categories: [LedgerCategory], accounts: [LedgerAccount]) -> String {
        let categoryLookup = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let accountLookup = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })

        var rows: [String] = ["\u{FEFF}日期,类型,金额,分类,账户,备注"]
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            let categoryName = entry.categoryID.flatMap { categoryLookup[$0]?.name } ?? "未分类"
            let accountName = accountLookup[entry.accountID]?.name ?? "未知账户"
            let targetName = entry.targetAccountID.flatMap { accountLookup[$0]?.name } ?? ""
            let accountText = entry.kind == .transfer && !targetName.isEmpty ? "\(accountName) → \(targetName)" : accountName
            let row = [
                dateFormatter.string(from: entry.date),
                entry.kind.title,
                Money.plain(entry.amountMinor),
                categoryName,
                accountText,
                entry.note
            ].map(escape).joined(separator: ",")
            rows.append(row)
        }
        return rows.joined(separator: "\r\n")
    }

    static func escape(_ value: String) -> String {
        let needsQuoting = value.contains { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }
        guard needsQuoting else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
