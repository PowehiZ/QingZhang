import Foundation

/// App 与桌面小组件之间共享的轻量快照。
/// 通过 App Group 容器传递；没有 App Group 权限时（例如免费个人签名），
/// 写入与读取都会安全地失效，小组件退化成占位视图。
struct WidgetSnapshot: Codable, Hashable, Sendable {
    var bookName: String
    var monthExpense: Int64
    var monthIncome: Int64
    var todayExpense: Int64
    var budgetLimit: Int64?
    var budgetSpent: Int64
    var updatedAt: Date

    var balance: Int64 { monthIncome - monthExpense }
    var budgetRemaining: Int64? { budgetLimit.map { $0 - budgetSpent } }

    var budgetProgress: Double {
        guard let budgetLimit, budgetLimit > 0 else { return 0 }
        return min(max(Double(budgetSpent) / Double(budgetLimit), 0), 1)
    }

    static let preview = WidgetSnapshot(
        bookName: "我的账本",
        monthExpense: 383_170,
        monthIncome: 910_000,
        todayExpense: 5_200,
        budgetLimit: 600_000,
        budgetSpent: 383_170,
        updatedAt: Date()
    )
}

enum WidgetBridge {
    static let appGroupID = "group.com.powehiz.qingzhang"
    private static let snapshotFileName = "widget-snapshot.json"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static var isContainerAvailable: Bool {
        containerURL != nil
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func write(_ snapshot: WidgetSnapshot) {
        guard let container = containerURL else { return }
        do {
            let data = try encoder.encode(snapshot)
            try data.write(to: container.appendingPathComponent(snapshotFileName), options: .atomic)
        } catch {
            // 小组件数据只是展示副本，写失败不影响账本本身。
        }
    }

    static func read() -> WidgetSnapshot? {
        guard let container = containerURL else { return nil }
        let url = container.appendingPathComponent(snapshotFileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}
