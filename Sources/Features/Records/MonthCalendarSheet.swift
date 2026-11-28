import SwiftUI

/// 点月份弹出的日历面板：可以翻月、点某一天，或回到整月。
struct MonthCalendarSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let selectedDay: Date?
    private let allowsDaySelection: Bool
    private let onPick: (Date, Bool) -> Void

    @State private var displayedMonth: Date

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter
    }()

    private let weekdaySymbols = ["一", "二", "三", "四", "五", "六", "日"]

    init(
        initialMonth: Date,
        selectedDay: Date?,
        allowsDaySelection: Bool,
        onPick: @escaping (Date, Bool) -> Void
    ) {
        self.selectedDay = selectedDay
        self.allowsDaySelection = allowsDaySelection
        self.onPick = onPick
        let start = Calendar.current.dateInterval(of: .month, for: initialMonth)?.start ?? initialMonth
        _displayedMonth = State(initialValue: start)
    }

    var body: some View {
        VStack(spacing: 14) {
            header

            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            daysGrid

            if allowsDaySelection {
                Button {
                    onPick(displayedMonth, false)
                    dismiss()
                } label: {
                    Text("查看整月数据")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Theme.accent.opacity(0.14), in: Capsule())
                        .foregroundStyle(Theme.accentDeep)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .background(AppBackground())
        .presentationDetents([.height(allowsDaySelection ? 580 : 540)])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)

            Text(Self.monthFormatter.string(from: displayedMonth))
                .font(.display(19))
                .frame(minWidth: 118)
                .contentTransition(.numericText())

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Button("今天") {
                selectToday()
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.accentDeep)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.accent.opacity(0.14), in: Capsule())
            .buttonStyle(.plain)
        }
    }

    private var daysGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
            ForEach(0..<cells.count, id: \.self) { index in
                if let day = cells[index] {
                    dayCell(day)
                } else {
                    Color.clear
                        .frame(height: 46)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let calendar = Calendar.current
        let dayNumber = calendar.component(.day, from: day)
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isToday = calendar.isDateInToday(day)
        let hasEntries = entryDays.contains(calendar.startOfDay(for: day))

        return Button {
            onPick(day, allowsDaySelection)
            dismiss()
        } label: {
            VStack(spacing: 3) {
                Text("\(dayNumber)")
                    .font(.system(size: 15, weight: isSelected ? .bold : .regular, design: .rounded))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .frame(width: 34, height: 34)
                    .background {
                        if isSelected {
                            Circle().fill(Theme.accent)
                        } else if isToday {
                            Circle().strokeBorder(Theme.accent.opacity(0.55), lineWidth: 1.2)
                        }
                    }

                Circle()
                    .fill(hasEntries ? Theme.accent : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var cells: [Date?] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: displayedMonth),
              let range = calendar.range(of: .day, in: .month, for: interval.start) else {
            return []
        }
        // 周一作为一周的第一天
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday + 5) % 7
        var result: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            result.append(calendar.date(byAdding: .day, value: day - 1, to: interval.start))
        }
        return result
    }

    private var entryDays: Set<Date> {
        let calendar = Calendar.current
        return Set(store.document.entries.map { calendar.startOfDay(for: $0.date) })
    }

    private func shiftMonth(_ value: Int) {
        guard let next = Calendar.current.date(byAdding: .month, value: value, to: displayedMonth) else { return }
        withAnimation(.snappy(duration: 0.2)) {
            displayedMonth = next
        }
    }

    private func selectToday() {
        let today = Date()
        if let start = Calendar.current.dateInterval(of: .month, for: today)?.start {
            displayedMonth = start
        }
        onPick(today, allowsDaySelection)
        dismiss()
    }
}
