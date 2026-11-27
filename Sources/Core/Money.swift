import Foundation

/// 金额统一以「分」为最小单位存储，避免浮点误差。
struct Money: Hashable, Codable, Sendable {
    var minorUnits: Int64

    init(_ minorUnits: Int64 = 0) {
        self.minorUnits = minorUnits
    }

    static let zero = Money(0)

    var isZero: Bool { minorUnits == 0 }
    var isNegative: Bool { minorUnits < 0 }
    var yuan: Double { Double(minorUnits) / 100.0 }

    static func + (lhs: Money, rhs: Money) -> Money { Money(lhs.minorUnits + rhs.minorUnits) }
    static func - (lhs: Money, rhs: Money) -> Money { Money(lhs.minorUnits - rhs.minorUnits) }
    static func += (lhs: inout Money, rhs: Money) { lhs.minorUnits += rhs.minorUnits }

    /// 带货币符号与千分位的展示文本，例如 `¥1,234.56`、`-¥0.05`。
    static func format(_ minorUnits: Int64, symbol: String = "¥") -> String {
        let negative = minorUnits < 0
        let magnitude = minorUnits.magnitude
        let whole = magnitude / 100
        let cents = magnitude % 100

        var grouped = ""
        for (index, character) in String(whole).reversed().enumerated() {
            if index > 0 && index % 3 == 0 { grouped.append(",") }
            grouped.append(character)
        }
        let integerPart = String(grouped.reversed())
        let fraction = String(format: "%02d", Int(cents))
        return (negative ? "-" : "") + symbol + integerPart + "." + fraction
    }

    /// 只保留数字与小数点的文本，便于二次编辑，例如 `1234.56`。
    static func plainInput(_ minorUnits: Int64) -> String {
        let negative = minorUnits < 0
        let magnitude = minorUnits.magnitude
        let whole = magnitude / 100
        let cents = magnitude % 100
        return (negative ? "-" : "") + "\(whole)." + String(format: "%02d", Int(cents))
    }

    /// CSV / 备份里使用的无符号金额文本，例如 `1234.56`。
    static func plain(_ minorUnits: Int64) -> String {
        let negative = minorUnits < 0
        let magnitude = minorUnits.magnitude
        let whole = magnitude / 100
        let cents = magnitude % 100
        return (negative ? "-" : "") + "\(whole)." + String(format: "%02d", Int(cents))
    }

    /// 解析键盘输入。最多两位小数，最多 9 位整数，超限或非法返回 nil。
    static func parse(_ text: String) -> Int64? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard !trimmed.hasPrefix("-") else { return nil }

        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }

        let integerPart = String(parts[0])
        guard integerPart.count <= 9, integerPart.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        guard let whole = Int64(integerPart.isEmpty ? "0" : integerPart) else { return nil }

        var cents: Int64 = 0
        if parts.count == 2 {
            let fraction = String(parts[1])
            guard fraction.count <= 2, fraction.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            let padded = fraction.padding(toLength: 2, withPad: "0", startingAt: 0)
            guard let fractionValue = Int64(padded.isEmpty ? "0" : padded) else { return nil }
            cents = fractionValue
        }
        return whole * 100 + cents
    }
}
