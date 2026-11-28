import Foundation

/// 金额统一以「分」为最小单位存储，避免浮点误差。
/// 同时被 App 与桌面小组件编译，两边展示保持一致。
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

    /// 日历、小组件里用的紧凑金额：45、17.8、1.2k、3.4万。
    static func compact(_ minorUnits: Int64) -> String {
        let value = Double(minorUnits) / 100
        let magnitude = abs(value)
        let sign = value < 0 ? "-" : ""

        if magnitude >= 10_000 {
            return sign + String(format: "%.1f万", magnitude / 10_000)
        }
        if magnitude >= 1_000 {
            return sign + String(format: "%.1fk", magnitude / 1_000)
        }
        if magnitude.rounded() == magnitude {
            return sign + String(format: "%.0f", magnitude)
        }
        return sign + String(format: "%.1f", magnitude)
    }

    /// 解析任意来源的金额文本（CSV 里可能带 ¥、￥、逗号、负号）。
    static func parseFlexible(_ text: String) -> Int64? {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = cleaned.replacingOccurrences(of: "¥", with: "")
        cleaned = cleaned.replacingOccurrences(of: "￥", with: "")
        cleaned = cleaned.replacingOccurrences(of: "CNY", with: "", options: .caseInsensitive)
        cleaned = cleaned.replacingOccurrences(of: ",", with: "")
        cleaned = cleaned.replacingOccurrences(of: " ", with: "")
        cleaned = cleaned.replacingOccurrences(of: "\u{00A0}", with: "")
        guard !cleaned.isEmpty else { return nil }

        let negative = cleaned.hasPrefix("-")
        if negative { cleaned.removeFirst() }

        let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }

        let integerPart = String(parts[0])
        guard integerPart.count <= 9, integerPart.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        guard let whole = Int64(integerPart.isEmpty ? "0" : integerPart) else { return nil }

        var cents: Int64 = 0
        if parts.count == 2 {
            var fraction = String(parts[1])
            guard fraction.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            if fraction.count > 2 { fraction = String(fraction.prefix(2)) }
            let padded = fraction.padding(toLength: 2, withPad: "0", startingAt: 0)
            cents = Int64(padded.isEmpty ? "0" : padded) ?? 0
        }
        let value = whole * 100 + cents
        return negative ? -value : value
    }
}
