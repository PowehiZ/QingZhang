import Foundation

struct BillImportResult {
    var entries: [LedgerEntry] = []
    var total = 0
    var matched = 0
    var autoMatched = 0
    var skipped = 0
    var issues: [String] = []

    var message: String {
        var parts: [String] = []
        parts.append("识别 \(total) 行，导入 \(entries.count) 笔")
        if matched > 0 {
            parts.append("分类匹配 \(matched) 笔（关键词自动识别 \(autoMatched) 笔）")
        }
        if skipped > 0 {
            parts.append("跳过 \(skipped) 行")
        }
        if !issues.isEmpty {
            parts.append(issues.prefix(2).joined(separator: "；"))
        }
        return parts.joined(separator: "，") + "。"
    }
}

/// 解析微信 / 支付宝 / 轻账自身导出的 CSV 账单，并把分类自动对上。
enum BillImporter {
    static func parse(
        text: String,
        document: LedgerDocument,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> BillImportResult {
        var result = BillImportResult()
        let rows = CSVParser.rows(from: text)
        guard let headerIndex = rows.firstIndex(where: isHeaderRow) else {
            result.issues.append("没有找到表头，需要包含「金额」以及「时间」或「日期」列")
            return result
        }

        let header = rows[headerIndex]
        let columns = Columns(header: header)

        guard let amountColumns = columns.amount, !amountColumns.isEmpty else {
            result.issues.append("表头里没有金额列")
            return result
        }

        let defaultAccount = sortedAccounts(document).first
        guard defaultAccount != nil else {
            result.issues.append("账本里没有可用账户")
            return result
        }

        let dataRows = rows.dropFirst(headerIndex + 1)
        let preamble = rows.prefix(headerIndex)
            .map { $0.joined(separator: " ") }
            .joined(separator: " ")

        for row in dataRows {
            let cells = row.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard cells.contains(where: { !$0.isEmpty }) else { continue }
            result.total += 1

            guard let amountText = columns.value(at: amountColumns, in: cells),
                  let rawAmount = Money.parseFlexible(amountText),
                  rawAmount != 0 else {
                result.skipped += 1
                continue
            }

            let typeText = columns.type.flatMap { cells[safe: $0] } ?? ""
            guard let kind = resolveKind(typeText: typeText, amount: rawAmount) else {
                result.skipped += 1
                continue
            }

            let accountCell = columns.account.flatMap { cells[safe: $0] } ?? ""
            let account = resolveAccount(accountCell, document: document)
                ?? resolveAccount(preamble, document: document)
                ?? defaultAccount
            guard let account else {
                result.skipped += 1
                continue
            }

            guard let date = resolveDate(columns.dates.compactMap { cells[safe: $0] }, calendar: calendar) else {
                result.skipped += 1
                continue
            }

            let categoryText = columns.category.flatMap { cells[safe: $0] } ?? ""
            let noteText = columns.notes.compactMap { cells[safe: $0] }
                .filter { !$0.isEmpty }
                .joined(separator: " · ")

            let matchedText = ([categoryText, noteText].filter { !$0.isEmpty }).joined(separator: " ")
            let category = resolveCategory(
                explicit: categoryText,
                text: matchedText,
                kind: kind,
                document: document,
                result: &result
            )

            let entry = LedgerEntry(
                kind: kind,
                amountMinor: abs(rawAmount),
                categoryID: category?.id,
                accountID: account.id,
                targetAccountID: nil,
                date: date,
                note: String(noteText.prefix(80))
            )

            if isDuplicate(entry, in: document.entries) {
                result.skipped += 1
                continue
            }

            if category != nil { result.matched += 1 }
            result.entries.append(entry)
        }

        if result.entries.isEmpty && result.issues.isEmpty {
            result.issues.append("没有可导入的收支记录")
        }
        return result
    }

    // MARK: - 列识别

    private struct Columns {
        var dates: [Int] = []
        var amount: [Int]?
        var type: Int?
        var category: Int?
        var account: Int?
        var notes: [Int] = []

        init(header: [String]) {
            dates = BillImporter.columnIndexes(
                candidates: ["付款时间", "交易创建时间", "交易时间", "创建时间", "时间", "日期"],
                in: header
            )
            amount = BillImporter.columnIndexes(candidates: ["金额", "交易金额"], in: header)
            type = BillImporter.columnIndexes(candidates: ["收/支", "收支", "交易类型", "类型"], in: header).first
            category = BillImporter.columnIndexes(candidates: ["交易分类", "分类", "类别"], in: header).first
            account = BillImporter.columnIndexes(candidates: ["支付方式", "收/付款方式", "付款方式", "账户"], in: header).first
            notes = BillImporter.columnIndexes(
                candidates: ["交易对方", "商品说明", "商品名称", "商品", "商户", "备注", "摘要", "说明"],
                in: header
            )
        }

        func value(at indexes: [Int], in cells: [String]) -> String? {
            for index in indexes {
                if let value = cells[safe: index], !value.isEmpty {
                    return value
                }
            }
            return nil
        }
    }

    private static func isHeaderRow(_ row: [String]) -> Bool {
        let normalized = row.map(normalize)
        let hasAmount = normalized.contains { $0.contains("金额") }
        let hasDate = normalized.contains { $0.contains("时间") || $0.contains("日期") }
        return hasAmount && hasDate
    }

    private static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .lowercased()
    }

    private static func columnIndexes(candidates: [String], in header: [String]) -> [Int] {
        var result: [Int] = []
        for candidate in candidates {
            for (index, cell) in header.enumerated() where normalize(cell).contains(normalize(candidate)) {
                if !result.contains(index) {
                    result.append(index)
                }
            }
        }
        return result
    }

    // MARK: - 字段解析

    private static func resolveKind(typeText: String, amount: Int64) -> EntryKind? {
        let text = typeText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.contains("不计") || text.contains("中性") || text.contains("转账") || text.contains("其他") {
            return nil
        }
        if text.contains("收入") || text == "收" || text.contains("入账") {
            return .income
        }
        if text.contains("支出") || text == "支" || text.contains("出账") {
            return .expense
        }
        // 没有收支列时，默认按支出处理（常见账单导出都以支出为主）。
        return .expense
    }

    private static func resolveCategory(
        explicit: String,
        text: String,
        kind: EntryKind,
        document: LedgerDocument,
        result: inout BillImportResult
    ) -> LedgerCategory? {
        let trimmed = explicit.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            if let exact = document.categories.first(where: { $0.kind == kind && $0.name == trimmed }) {
                return exact
            }
            if let partial = document.categories.first(where: { $0.kind == kind && trimmed.contains($0.name) && !$0.name.isEmpty }) {
                return partial
            }
        }

        if let matched = CategoryMatcher.match(text: text, kind: kind, categories: document.categories) {
            result.autoMatched += 1
            return matched
        }

        return document.categories.first { $0.kind == kind && $0.name == "其他" }
    }

    private static func resolveAccount(_ text: String, document: LedgerDocument) -> LedgerAccount? {
        let lowered = text.lowercased()
        guard !lowered.isEmpty else { return nil }
        if let exact = document.accounts.first(where: { !$0.name.isEmpty && lowered.contains($0.name.lowercased()) }) {
            return exact
        }
        if lowered.contains("微信") {
            return document.accounts.first { $0.name.contains("微信") }
        }
        if lowered.contains("支付宝") {
            return document.accounts.first { $0.name.contains("支付宝") }
        }
        if lowered.contains("银行") || lowered.contains("卡") {
            return document.accounts.first { $0.name.contains("银行") || $0.name.contains("卡") }
        }
        if lowered.contains("现金") {
            return document.accounts.first { $0.name.contains("现金") }
        }
        return nil
    }

    private static func sortedAccounts(_ document: LedgerDocument) -> [LedgerAccount] {
        document.accounts.sorted { $0.sortIndex < $1.sortIndex }
    }

    private static func resolveDate(_ candidates: [String], calendar: Calendar) -> Date? {
        for text in candidates {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            for formatter in DateFormatters.all {
                if let date = formatter.date(from: trimmed) {
                    return date
                }
            }
            if let date = ISO8601DateFormatter().date(from: trimmed) {
                return date
            }
        }
        return nil
    }

    private static func isDuplicate(_ entry: LedgerEntry, in existing: [LedgerEntry]) -> Bool {
        existing.contains { candidate in
            candidate.kind == entry.kind
                && candidate.amountMinor == entry.amountMinor
                && abs(candidate.date.timeIntervalSince(entry.date)) < 120
        }
    }
}

enum DateFormatters {
    static let all: [DateFormatter] = {
        let formats = [
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy-MM-dd",
            "yyyy/MM/dd HH:mm:ss",
            "yyyy/MM/dd HH:mm",
            "yyyy/MM/dd",
            "yyyy年M月d日 HH:mm:ss",
            "yyyy年M月d日 HH:mm",
            "yyyy年M月d日",
            "yyyy.MM.dd HH:mm:ss",
            "yyyy.MM.dd"
        ]
        return formats.map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.dateFormat = format
            formatter.isLenient = true
            return formatter
        }
    }()
}

enum CSVParser {
    /// 支持引号、转义引号、CRLF 的最小 CSV 解析器。
    static func rows(from text: String) -> [[String]] {
        var source = text
        if source.hasPrefix("\u{FEFF}") {
            source.removeFirst()
        }
        // Swift 会把 CRLF 当成一个 Character，必须先归一化，
        // 否则微信/支付宝导出的 CRLF 账单不会按行切分。
        source = source.replacingOccurrences(of: "\r\n", with: "\n")
        source = source.replacingOccurrences(of: "\r", with: "\n")

        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var index = source.startIndex

        while index < source.endIndex {
            let character = source[index]

            if inQuotes {
                if character == "\"" {
                    let next = source.index(after: index)
                    if next < source.endIndex, source[next] == "\"" {
                        field.append("\"")
                        index = source.index(after: next)
                        continue
                    }
                    inQuotes = false
                } else {
                    field.append(character)
                }
            } else {
                switch character {
                case "\"":
                    inQuotes = true
                case ",":
                    row.append(field)
                    field = ""
                case "\n":
                    row.append(field)
                    rows.append(row)
                    row = []
                    field = ""
                case "\r":
                    break
                default:
                    field.append(character)
                }
            }
            index = source.index(after: index)
        }

        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
