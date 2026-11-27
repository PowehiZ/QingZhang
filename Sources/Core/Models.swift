import Foundation

enum EntryKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        case .transfer: return "转账"
        }
    }

    var symbolName: String {
        switch self {
        case .expense: return "arrow.up.right"
        case .income: return "arrow.down.left"
        case .transfer: return "arrow.left.arrow.right"
        }
    }

    var colorHex: String {
        switch self {
        case .expense: return "#FF6B5A"
        case .income: return "#29D6A3"
        case .transfer: return "#5B8DEF"
        }
    }

    var isBalanceKind: Bool { self != .transfer }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var symbolName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }
}

struct LedgerCategory: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var emoji: String
    var colorHex: String
    var kind: EntryKind
    var sortIndex: Int = 0
    var isArchived: Bool = false

    static func defaults(kind: EntryKind, names: [(String, String, String)]) -> [LedgerCategory] {
        names.enumerated().map { index, item in
            LedgerCategory(name: item.0, emoji: item.1, colorHex: item.2, kind: kind, sortIndex: index)
        }
    }
}

struct LedgerAccount: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var emoji: String
    var colorHex: String
    var initialMinor: Int64 = 0
    var sortIndex: Int = 0
    var isArchived: Bool = false
}

struct LedgerEntry: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var kind: EntryKind
    var amountMinor: Int64
    var categoryID: UUID?
    var accountID: UUID
    var targetAccountID: UUID?
    var date: Date
    var note: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

/// categoryID 为 nil 时代表「总预算」，否则为该分类的每月预算。
struct LedgerBudget: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var categoryID: UUID?
    var amountMinor: Int64
    var isTotal: Bool { categoryID == nil }
}

struct LedgerSettings: Codable, Hashable, Sendable {
    var bookName: String = "我的账本"
    var currencySymbol: String = "¥"
    var enableBiometricLock: Bool = false
    var hapticsEnabled: Bool = true
    var appearance: AppearanceMode = .system

    init() {}

    init(
        bookName: String = "我的账本",
        currencySymbol: String = "¥",
        enableBiometricLock: Bool = false,
        hapticsEnabled: Bool = true,
        appearance: AppearanceMode = .system
    ) {
        self.bookName = bookName
        self.currencySymbol = currencySymbol
        self.enableBiometricLock = enableBiometricLock
        self.hapticsEnabled = hapticsEnabled
        self.appearance = appearance
    }

    private enum CodingKeys: String, CodingKey {
        case bookName
        case currencySymbol
        case enableBiometricLock
        case hapticsEnabled
        case appearance
    }

    /// 兼容旧版本备份：缺字段时回落到默认值，避免整本账读不出来。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bookName = try container.decodeIfPresent(String.self, forKey: .bookName) ?? "我的账本"
        currencySymbol = try container.decodeIfPresent(String.self, forKey: .currencySymbol) ?? "¥"
        enableBiometricLock = try container.decodeIfPresent(Bool.self, forKey: .enableBiometricLock) ?? false
        hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        appearance = try container.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .system
    }
}

struct LedgerDocument: Codable, Sendable {
    var schemaVersion: Int = 1
    var accounts: [LedgerAccount] = []
    var categories: [LedgerCategory] = []
    var entries: [LedgerEntry] = []
    var budgets: [LedgerBudget] = []
    var settings: LedgerSettings = LedgerSettings()

    func category(id: UUID?) -> LedgerCategory? {
        guard let id else { return nil }
        return categories.first { $0.id == id }
    }

    func account(id: UUID?) -> LedgerAccount? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }
}
