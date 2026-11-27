import WidgetKit
import SwiftUI

@main
struct QingZhangWidgetBundle: WidgetBundle {
    var body: some Widget {
        MonthSummaryWidget()
    }
}

struct MonthSummaryEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct MonthSummaryProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonthSummaryEntry {
        MonthSummaryEntry(date: Date(), snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (MonthSummaryEntry) -> Void) {
        completion(MonthSummaryEntry(date: Date(), snapshot: WidgetBridge.read() ?? .preview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MonthSummaryEntry>) -> Void) {
        let entry = MonthSummaryEntry(date: Date(), snapshot: WidgetBridge.read())
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
            ?? Date().addingTimeInterval(30 * 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct MonthSummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QingZhangMonthSummary", provider: MonthSummaryProvider()) { entry in
            MonthSummaryWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("本月收支")
        .description("本月支出、结余与预算进度，抬手就能看。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WidgetBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#127A66"), Color(hex: "#08231F")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color(hex: "#29D6A3").opacity(0.55), .clear],
                center: .topTrailing,
                startRadius: 4,
                endRadius: 160
            )
            RadialGradient(
                colors: [Color(hex: "#F5B942").opacity(0.25), .clear],
                center: .bottomLeading,
                startRadius: 4,
                endRadius: 140
            )
        }
    }
}

struct MonthSummaryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MonthSummaryEntry

    var body: some View {
        if let snapshot = entry.snapshot {
            if family == .systemMedium {
                medium(snapshot)
            } else {
                small(snapshot)
            }
        } else {
            placeholder
        }
    }

    private func small(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            header(snapshot)

            Text("本月支出")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))

            Text(Money.format(snapshot.monthExpense))
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Text("今日 \(Money.format(snapshot.todayExpense))")
                Text("结余 \(Money.format(snapshot.balance))")
            }
            .font(.system(size: 9, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.72))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .padding(2)
    }

    private func medium(_ snapshot: WidgetSnapshot) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                header(snapshot)

                Text("本月支出")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.62))

                Text(Money.format(snapshot.monthExpense))
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)

                Spacer(minLength: 0)

                HStack(spacing: 10) {
                    metric("收入", Money.format(snapshot.monthIncome))
                    metric("结余", Money.format(snapshot.balance))
                }
            }

            Spacer(minLength: 0)

            if let limit = snapshot.budgetLimit {
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.16), lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: snapshot.budgetProgress)
                            .stroke(
                                Color(hex: "#F5B942"),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(Int(snapshot.budgetProgress * 100))%")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 54, height: 54)

                    Text("预算剩余")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(Money.format(snapshot.budgetRemaining ?? 0))
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(width: 74)
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "target")
                        .font(.system(size: 18, weight: .light))
                    Text("未设预算")
                        .font(.system(size: 9))
                }
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 74)
            }
        }
        .padding(2)
    }

    private func header(_ snapshot: WidgetSnapshot) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 9))
            Text(snapshot.bookName)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(snapshot.updatedAt, format: .dateTime.month().day())
                .font(.system(size: 9, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.72))
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 9))
                Text("轻账")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white.opacity(0.75))

            Spacer(minLength: 0)

            Text("打开 App")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("同步本月账目")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))

            Spacer(minLength: 0)
        }
        .padding(2)
    }
}
