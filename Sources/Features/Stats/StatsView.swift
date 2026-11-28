import SwiftUI
import Charts

struct StatsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var month = Date()
    @State private var kind: EntryKind = .expense
    @State private var showCalendar = false

    private var interval: DateInterval { LedgerMath.monthInterval(for: month) }
    private var totals: [CategoryTotal] {
        LedgerMath.categoryTotals(
            entries: store.document.entries,
            categories: store.document.categories,
            kind: kind,
            interval: interval
        )
    }
    private var daily: [DailyTotal] {
        LedgerMath.dailyTotals(entries: store.document.entries, kind: kind, interval: interval)
    }
    private var totalAmount: Int64 { totals.reduce(0) { $0 + $1.minorUnits } }
    private var entryCount: Int {
        store.document.entries.filter { LedgerMath.contains(interval, $0.date) && $0.kind == kind }.count
    }
    private var dailyAverage: Int64 {
        guard totalAmount > 0 else { return 0 }
        return totalAmount / Int64(max(1, daysElapsed))
    }

    private var daysElapsed: Int {
        let calendar = Calendar.current
        let now = Date()
        if calendar.isDate(month, equalTo: now, toGranularity: .month) {
            return max(1, calendar.component(.day, from: now))
        }
        if month < now {
            return max(1, daily.count)
        }
        return 1
    }
    private var largest: Int64 {
        store.document.entries
            .filter { LedgerMath.contains(interval, $0.date) && $0.kind == kind }
            .map(\.amountMinor)
            .max() ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    overviewCard
                    trendCard
                    breakdownCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.bottom, 92, for: .scrollContent)
        }
        .background(AppBackground())
        .sheet(isPresented: $showCalendar) {
            MonthCalendarSheet(initialMonth: month, selectedDay: nil, allowsDaySelection: false) { date, _ in
                month = LedgerMath.monthInterval(for: date).start
            }
        }
    }

    private var header: some View {
        HStack {
            Text("统计")
                .font(.display(26))
            Spacer()
            MonthSwitcher(month: $month, onTapTitle: { showCalendar = true })
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("类型", selection: $kind) {
                Text("支出").tag(EntryKind.expense)
                Text("收入").tag(EntryKind.income)
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 4) {
                Text(kind == .expense ? "本月支出" : "本月收入")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(Money.format(totalAmount))
                    .font(.amount(34, weight: .bold))
                    .foregroundStyle(kind == .expense ? Theme.expense : Theme.income)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }

            HStack(spacing: 0) {
                statItem(title: "笔数", value: "\(entryCount)")
                statDivider
                statItem(title: "日均", value: Money.format(dailyAverage))
                statDivider
                statItem(title: "最大单笔", value: Money.format(largest))
            }
        }
        .padding(18)
        .glassCard()
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(width: 1, height: 26)
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.amount(13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "每日趋势")
                Spacer()
                Text("\(daily.count) 天")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Chart {
                ForEach(daily) { item in
                    BarMark(
                        x: .value("日期", item.day, unit: .day),
                        y: .value("金额", item.yuan)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [kind == .expense ? Theme.expense : Theme.income, (kind == .expense ? Theme.expense : Theme.income).opacity(0.55)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .cornerRadius(3)
                }
            }
            .frame(height: 140)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine().foregroundStyle(.clear)
                    AxisTick().foregroundStyle(.clear)
                    AxisValueLabel(format: .dateTime.day())
                        .font(.system(size: 9))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(compactMoney(amount))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private var breakdownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "分类占比")

            if totals.isEmpty {
                EmptyStateView(
                    symbol: "chart.pie",
                    title: "还没有数据",
                    message: kind == .expense ? "记几笔支出，这里就会出现分类占比。" : "记几笔收入，这里就会出现分类占比。"
                )
            } else {
                ZStack {
                    Chart(totals) { item in
                        SectorMark(
                            angle: .value("金额", Double(item.minorUnits) / 100.0),
                            innerRadius: .ratio(0.68),
                            angularInset: 1.6
                        )
                        .cornerRadius(3)
                        .foregroundStyle(Color(hex: item.colorHex))
                    }
                    .frame(height: 180)
                    .chartLegend(.hidden)

                    VStack(spacing: 2) {
                        Text("合计")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(Money.format(totalAmount))
                            .font(.amount(17, weight: .bold))
                    }
                }

                VStack(spacing: 10) {
                    ForEach(totals) { item in
                        categoryRow(item)
                    }
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private func categoryRow(_ item: CategoryTotal) -> some View {
        HStack(spacing: 10) {
            IconBadge(emoji: item.emoji, colorHex: item.colorHex, size: 34)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                    Spacer()
                    Text(percentText(item))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                ProgressBarView(progress: share(item), tint: Color(hex: item.colorHex), height: 5)
            }

            Text(Money.format(item.minorUnits))
                .font(.amount(13, weight: .semibold))
                .frame(minWidth: 74, alignment: .trailing)
        }
    }

    private func share(_ item: CategoryTotal) -> Double {
        guard totalAmount > 0 else { return 0 }
        return Double(item.minorUnits) / Double(totalAmount)
    }

    private func percentText(_ item: CategoryTotal) -> String {
        String(format: "%.1f%%", share(item) * 100)
    }

    private func compactMoney(_ yuan: Double) -> String {
        if yuan >= 10000 {
            return String(format: "%.1f万", yuan / 10000)
        }
        if yuan >= 1000 {
            return String(format: "%.0fk", yuan / 1000)
        }
        return String(format: "%.0f", yuan)
    }
}
