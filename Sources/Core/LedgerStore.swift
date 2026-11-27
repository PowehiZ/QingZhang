import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class LedgerStore {
    private(set) var document: LedgerDocument
    private(set) var storageWarning: String?

    private let fileURL: URL?
    private let isDemo: Bool

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    init(demo: Bool = false, fileURL: URL? = nil) {
        self.isDemo = demo
        let resolvedURL = fileURL ?? Self.defaultFileURL()
        self.fileURL = resolvedURL

        if demo {
            self.document = DemoData.document()
        } else if let resolvedURL,
                  let data = try? Data(contentsOf: resolvedURL),
                  let decoded = try? Self.decoder.decode(LedgerDocument.self, from: data) {
            self.document = decoded
        } else {
            self.document = SeedData.document()
        }

        syncWidgetSnapshot()
    }

    // MARK: - 存储

    static func defaultFileURL() -> URL? {
        let manager = FileManager.default
        guard let base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = base.appendingPathComponent("QingZhang", isDirectory: true)
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("ledger.json")
    }

    private func persist() {
        guard !isDemo, let fileURL else { return }
        do {
            let data = try Self.encoder.encode(document)
            try data.write(to: fileURL, options: .atomic)
            if storageWarning != nil { storageWarning = nil }
        } catch {
            storageWarning = "保存失败：\(error.localizedDescription)"
        }
        syncWidgetSnapshot()
    }

    /// 把当月摘要写进 App Group，供桌面小组件展示。
    private func syncWidgetSnapshot() {
        guard !isDemo else { return }
        let calendar = Calendar.current
        let now = Date()
        let interval = LedgerMath.monthInterval(for: now, calendar: calendar)
        let summary = LedgerMath.summary(entries: document.entries, in: interval)
        let todayStart = calendar.startOfDay(for: now)
        let todayExpense = document.entries
            .filter { $0.kind == .expense && $0.date >= todayStart }
            .reduce(Int64(0)) { $0 + $1.amountMinor }
        let totalBudget = document.budgets.first { $0.isTotal }?.amountMinor
        let spent = LedgerMath.totalExpense(entries: document.entries, interval: interval)

        let snapshot = WidgetSnapshot(
            bookName: document.settings.bookName,
            monthExpense: summary.expense,
            monthIncome: summary.income,
            todayExpense: todayExpense,
            budgetLimit: totalBudget,
            budgetSpent: spent,
            updatedAt: now
        )
        WidgetBridge.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func reloadFromDisk() {
        guard !isDemo, let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? Self.decoder.decode(LedgerDocument.self, from: data) {
            document = decoded
        }
    }

    // MARK: - 明细

    func add(_ entry: LedgerEntry) {
        var copy = entry
        copy.updatedAt = Date()
        document.entries.append(copy)
        persist()
    }

    func update(_ entry: LedgerEntry) {
        guard let index = document.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        var copy = entry
        copy.updatedAt = Date()
        document.entries[index] = copy
        persist()
    }

    func delete(entryID: UUID) {
        document.entries.removeAll { $0.id == entryID }
        persist()
    }

    /// 批量导入（CSV 账单），只落盘一次。
    @discardableResult
    func importEntries(_ newEntries: [LedgerEntry]) -> Int {
        guard !newEntries.isEmpty else { return 0 }
        document.entries.append(contentsOf: newEntries)
        persist()
        return newEntries.count
    }

    func entries(in interval: DateInterval) -> [LedgerEntry] {
        LedgerMath.entries(document.entries, in: interval)
    }

    func search(_ keyword: String, in interval: DateInterval) -> [LedgerEntry] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let inMonth = entries(in: interval)
        guard !trimmed.isEmpty else { return inMonth }
        let lowered = trimmed.lowercased()
        return inMonth.filter { entry in
            if entry.note.lowercased().contains(lowered) { return true }
            if let category = document.category(id: entry.categoryID), category.name.lowercased().contains(lowered) { return true }
            if let account = document.account(id: entry.accountID), account.name.lowercased().contains(lowered) { return true }
            if Money.plain(entry.amountMinor).contains(lowered) { return true }
            if Money.format(entry.amountMinor).lowercased().contains(lowered) { return true }
            return false
        }
    }

    // MARK: - 分类

    func addCategory(_ category: LedgerCategory) {
        var copy = category
        copy.sortIndex = (document.categories.filter { $0.kind == category.kind }.map(\.sortIndex).max() ?? -1) + 1
        document.categories.append(copy)
        persist()
    }

    func updateCategory(_ category: LedgerCategory) {
        guard let index = document.categories.firstIndex(where: { $0.id == category.id }) else { return }
        document.categories[index] = category
        persist()
    }

    /// 删除分类：该分类下的流水变为「未分类」；每种类型至少保留一个分类。
    func deleteCategory(id: UUID) {
        guard let category = document.categories.first(where: { $0.id == id }) else { return }
        let sameKind = document.categories.filter { $0.kind == category.kind }
        guard sameKind.count > 1 else { return }
        document.categories.removeAll { $0.id == id }
        for index in document.entries.indices where document.entries[index].categoryID == id {
            document.entries[index].categoryID = nil
        }
        document.budgets.removeAll { $0.categoryID == id }
        persist()
    }

    func categories(kind: EntryKind, includeArchived: Bool = false) -> [LedgerCategory] {
        document.categories
            .filter { $0.kind == kind && (includeArchived || !$0.isArchived) }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    // MARK: - 账户

    func addAccount(_ account: LedgerAccount) {
        var copy = account
        copy.sortIndex = (document.accounts.map(\.sortIndex).max() ?? -1) + 1
        document.accounts.append(copy)
        persist()
    }

    func updateAccount(_ account: LedgerAccount) {
        guard let index = document.accounts.firstIndex(where: { $0.id == account.id }) else { return }
        document.accounts[index] = account
        persist()
    }

    /// 删除账户：该账户下的流水改记到剩下的第一个账户；至少保留一个账户。
    func deleteAccount(id: UUID) {
        guard document.accounts.count > 1 else { return }
        guard let fallback = document.accounts.first(where: { $0.id != id }) else { return }
        document.accounts.removeAll { $0.id == id }
        for index in document.entries.indices {
            if document.entries[index].accountID == id {
                document.entries[index].accountID = fallback.id
            }
            if document.entries[index].targetAccountID == id {
                document.entries[index].targetAccountID = fallback.id
            }
        }
        persist()
    }

    func accounts(includeArchived: Bool = false) -> [LedgerAccount] {
        document.accounts
            .filter { includeArchived || !$0.isArchived }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    // MARK: - 预算

    func upsertBudget(_ budget: LedgerBudget) {
        if let index = document.budgets.firstIndex(where: {
            ($0.categoryID == nil && budget.categoryID == nil) || ($0.categoryID != nil && $0.categoryID == budget.categoryID)
        }) {
            document.budgets[index].amountMinor = budget.amountMinor
        } else {
            document.budgets.append(budget)
        }
        persist()
    }

    func removeBudget(id: UUID) {
        document.budgets.removeAll { $0.id == id }
        persist()
    }

    // MARK: - 设置

    func setBookName(_ name: String) {
        document.settings.bookName = name
        persist()
    }

    func setBiometricLock(_ enabled: Bool) {
        document.settings.enableBiometricLock = enabled
        persist()
    }

    func setAppearance(_ mode: AppearanceMode) {
        document.settings.appearance = mode
        persist()
    }

    // MARK: - 导入导出

    func backupData() throws -> Data {
        try Self.encoder.encode(document)
    }

    func csvText() -> String {
        CSVExport.make(entries: document.entries, categories: document.categories, accounts: document.accounts)
    }

    func replaceAll(with newDocument: LedgerDocument) {
        document = newDocument
        persist()
    }

    func clearAllEntries() {
        document.entries.removeAll()
        persist()
    }

    func resetToSeed() {
        document = SeedData.document()
        persist()
    }
}
