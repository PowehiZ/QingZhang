import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(hex: "#29D6A3")
    static let accentDeep = Color(hex: "#0E7C66")
    static let expense = Color(hex: "#FF6B5A")
    static let income = Color(hex: "#29D6A3")
    static let gold = Color(hex: "#F5B942")
    static let sky = Color(hex: "#5B8DEF")
    static let ink = Color(hex: "#0B1F1B")

    static let cardRadius: CGFloat = 26
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        switch cleaned.count {
        case 3:
            red = Double((value >> 8) & 0xF) / 15
            green = Double((value >> 4) & 0xF) / 15
            blue = Double(value & 0xF) / 15
            alpha = 1
        case 6:
            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
            alpha = 1
        case 8:
            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255
        default:
            red = 0.5
            green = 0.5
            blue = 0.5
            alpha = 1
        }
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension Font {
    static func amount(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
            RadialGradient(
                colors: [Theme.accent.opacity(0.24), Theme.accent.opacity(0.0)],
                center: UnitPoint(x: 0.05, y: -0.05),
                startRadius: 8,
                endRadius: 460
            )
            RadialGradient(
                colors: [Theme.gold.opacity(0.16), Theme.gold.opacity(0.0)],
                center: UnitPoint(x: 1.0, y: 0.08),
                startRadius: 8,
                endRadius: 340
            )
            RadialGradient(
                colors: [Theme.sky.opacity(0.14), Theme.sky.opacity(0.0)],
                center: UnitPoint(x: 0.5, y: 1.05),
                startRadius: 8,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
    }
}

struct GlassCard: ViewModifier {
    var radius: CGFloat = Theme.cardRadius
    var tint: Color = .white

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [tint.opacity(0.14), tint.opacity(0.02)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.45), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            }
            .shadow(color: Color.black.opacity(0.10), radius: 20, x: 0, y: 10)
    }
}

extension View {
    func glassCard(radius: CGFloat = Theme.cardRadius, tint: Color = .white) -> some View {
        modifier(GlassCard(radius: radius, tint: tint))
    }
}

struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(.secondary)
    }
}

struct ProgressBarView: View {
    var progress: Double
    var tint: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.7), tint],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, min(1, progress)) * proxy.size.width)
            }
        }
        .frame(height: height)
    }
}

struct MonthSwitcher: View {
    @Binding var month: Date
    var tint: Color = .primary

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter
    }()

    var body: some View {
        HStack(spacing: 2) {
            Button {
                shift(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)

            Text(Self.formatter.string(from: month))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .frame(minWidth: 96)
                .contentTransition(.numericText())

            Button {
                shift(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(tint)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private func shift(_ value: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: value, to: month) {
            withAnimation(.snappy(duration: 0.25)) {
                month = next
            }
        }
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.accent)
                .frame(width: 76, height: 76)
                .background(Theme.accent.opacity(0.12), in: Circle())

            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Theme.accent, in: Capsule())
                    .foregroundStyle(.white)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

struct AmountText: View {
    let minorUnits: Int64
    var size: CGFloat = 17
    var color: Color = .primary
    var weight: Font.Weight = .semibold

    var body: some View {
        Text(Money.format(minorUnits))
            .font(.amount(size, weight: weight))
            .foregroundStyle(color)
            .contentTransition(.numericText())
    }
}

struct IconBadge: View {
    let emoji: String
    var colorHex: String = "#94A3B8"
    var size: CGFloat = 44

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.42))
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(Color(hex: colorHex).opacity(0.16))
            )
            .overlay(
                Circle()
                    .strokeBorder(Color(hex: colorHex).opacity(0.28), lineWidth: 0.8)
            )
    }
}
