import SwiftUI

struct RecordsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var month = Date()
    @State private var selectedDay: Date?
    @State private var showCalendar = false
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var showAdd = false
    @State private var editingEntry: LedgerEntry?

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    private var interval: DateInterval {
        if let selectedDay {
            return LedgerMath.dayInterval(for: selectedDay)
        }
        return LedgerMath.monthInterval(for: month)
    }
    private var visibleEntries: [LedgerEntry] { store.search(searchText, in: interval) }
    private var days: [EntryDay] { LedgerMath.groupsByDay(entries: visibleEntries, in: interval) }
    private var summary: (expense: Int64, income: Int64) { LedgerMath.summary(entries: visibleEntries, in: interval) }
    private var categoryLookup: [UUID: LedgerCategory] {
        Dictionary(uniqueKeysWithValues: store.document.categories.map { ($0.id, $0) })
    }
    private var accountLookup: [UUID: LedgerAccount] {
        Dictionary(uniqueKeysWithValues: store.document.accounts.map { ($0.id, $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if showSearch {
                searchField
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            content
        }
        .background(AppBackground())
        .overlay(alignment: .bottomTrailing) { addButton }
        .sheet(isPresented: $showAdd) {
            QuickAddView(defaultDate: selectedDay ?? Date())
        }
        .sheet(item: $editingEntry) { entry in
            QuickAddView(existing: entry)
        }
        .sheet(isPresented: $showCalendar) {
            MonthCalendarSheet(
                initialMonth: selectedDay ?? month,
                selectedDay: selectedDay,
                allowsDaySelection: true
            ) { date, isDay in
                let calendar = Calendar.current
                if isDay {
                    month = date
                    selectedDay = calendar.startOfDay(for: date)
                } else {
                    month = LedgerMath.monthInterval(for: date, calendar: calendar).start
                    selectedDay = nil
                }
            }
        }
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard arguments.contains("-show-add") || arguments.contains("-show-calendar") else { return }
            try? await Task.sleep(nanoseconds: 600_000_000)
            if arguments.contains("-show-add") {
                showAdd = true
            }
            if arguments.contains("-show-calendar") {
                showCalendar = true
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.document.settings.bookName)
                    .font(.display(21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            periodSwitcher

            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    showSearch.toggle()
                    if !showSearch { searchText = "" }
                }
            } label: {
                Image(systemName: showSearch ? "xmark" : "magnifyingglass")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(Color.primary.opacity(0.06), in: Circle())
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .padding(.bottom, 8)
    }

    private var subtitle: String {
        if searchText.isEmpty {
            let period = selectedDay == nil ? "本月" : "当天"
            return "\(period) \(visibleEntries.count) 笔 · 仅存本机"
        }
        return "找到 \(visibleEntries.count) 笔"
    }

    private var periodTitle: String {
        if let selectedDay {
            return Self.dayFormatter.string(from: selectedDay)
        }
        return Self.monthFormatter.string(from: month)
    }

    private var periodSwitcher: some View {
        HStack(spacing: 0) {
            Button {
                shiftPeriod(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)

            Button {
                showCalendar = true
            } label: {
                HStack(spacing: 4) {
                    Text(periodTitle)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 84)
            }
            .buttonStyle(.plain)

            Button {
                shiftPeriod(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.primary)
        .background(Color.primary.opacity(0.06), in: Capsule())
        .accessibilityLabel("选择月份或日期")
    }

    private func shiftPeriod(_ value: Int) {
        let calendar = Calendar.current
        if let selectedDay {
            guard let next = calendar.date(byAdding: .day, value: value, to: selectedDay) else { return }
            withAnimation(.snappy(duration: 0.22)) {
                self.selectedDay = calendar.startOfDay(for: next)
                month = next
            }
        } else {
            guard let next = calendar.date(byAdding: .month, value: value, to: month) else { return }
            withAnimation(.snappy(duration: 0.22)) {
                month = next
            }
        }
    }

    private var emptyTitle: String {
        if !searchText.isEmpty { return "没有找到匹配的记录" }
        return selectedDay == nil ? "这个月还没有记录" : "这一天还没有记录"
    }

    private var emptyMessage: String {
        if !searchText.isEmpty { return "换个关键词试试，或者清空搜索。" }
        return selectedDay == nil ? "记下第一笔，三秒钟的事。" : "换个日期看看，或者补记一笔。"
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            TextField("搜索金额、备注、分类或账户", text: $searchText)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6))
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private var content: some View {
        List {
            Section {
                MonthSummaryCard(
                    expense: summary.expense,
                    income: summary.income,
                    count: visibleEntries.count,
                    periodTitle: selectedDay == nil ? "本月支出" : "当天支出",
                    isDayView: selectedDay != nil,
                    onShowMonth: {
                        withAnimation(.snappy(duration: 0.22)) {
                            selectedDay = nil
                        }
                    }
                )
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            if days.isEmpty {
                Section {
                    EmptyStateView(
                        symbol: "square.and.pencil",
                        title: emptyTitle,
                        message: emptyMessage,
                        actionTitle: searchText.isEmpty ? "记一笔" : nil,
                        action: searchText.isEmpty ? { showAdd = true } : nil
                    )
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            } else {
                ForEach(days) { day in
                    Section {
                        ForEach(day.entries) { entry in
                            EntryRow(
                                entry: entry,
                                category: entry.categoryID.flatMap { categoryLookup[$0] },
                                account: accountLookup[entry.accountID],
                                targetAccount: entry.targetAccountID.flatMap { accountLookup[$0] }
                            )
                            .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .contentShape(Rectangle())
                            .onTapGesture { editingEntry = entry }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.delete(entryID: entry.id)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        DayHeaderView(day: day)
                    }
                }
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(10)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .contentMargins(.bottom, 92, for: .scrollContent)
    }

    private var addButton: some View {
        Button {
            showAdd = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .background {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent, Theme.accentDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                .shadow(color: Theme.accentDeep.opacity(0.45), radius: 18, x: 0, y: 10)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 22)
        .padding(.bottom, 18)
        .accessibilityLabel("记一笔")
    }
}

struct MonthSummaryCard: View {
    let expense: Int64
    let income: Int64
    let count: Int
    var periodTitle: String = "本月支出"
    var isDayView: Bool = false
    var onShowMonth: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .bold))
                Text(periodTitle)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                Spacer()
                if isDayView, let onShowMonth {
                    Button("整月") {
                        onShowMonth()
                    }
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.18), in: Capsule())
                    .buttonStyle(.plain)
                }
                Text("\(count) 笔")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
            }
            .foregroundStyle(Color.white.opacity(0.72))

            Text(Money.format(expense))
                .font(.amount(40, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(.numericText())

            HStack(spacing: 0) {
                metric(title: "收入", value: Money.format(income), symbol: "arrow.down.left")
                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1, height: 28)
                    .padding(.horizontal, 16)
                metric(title: "结余", value: Money.format(income - expense), symbol: "equal")
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#1AA98B"), Color(hex: "#0D3E36"), Color(hex: "#08231F")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(Theme.accent.opacity(0.55))
                        .frame(width: 170, height: 170)
                        .blur(radius: 62)
                        .offset(x: 46, y: -62)
                }
                .overlay(alignment: .bottomLeading) {
                    Circle()
                        .fill(Theme.gold.opacity(0.30))
                        .frame(width: 130, height: 130)
                        .blur(radius: 54)
                        .offset(x: -34, y: 52)
                }
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
        }
        .shadow(color: Color(hex: "#0B3B33").opacity(0.35), radius: 24, x: 0, y: 12)
    }

    private func metric(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 8, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
            }
            .foregroundStyle(Color.white.opacity(0.62))

            Text(value)
                .font(.amount(15, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

struct EntryRow: View {
    let entry: LedgerEntry
    let category: LedgerCategory?
    let account: LedgerAccount?
    let targetAccount: LedgerAccount?

    private var displayName: String {
        if entry.kind == .transfer { return "转账" }
        return category?.name ?? "未分类"
    }

    private var displayEmoji: String {
        if entry.kind == .transfer { return "🔁" }
        return category?.emoji ?? "❓"
    }

    private var displayColor: String {
        if entry.kind == .transfer { return entry.kind.colorHex }
        return category?.colorHex ?? entry.kind.colorHex
    }

    private var detail: String {
        var parts: [String] = []
        if entry.kind == .transfer {
            let from = account?.name ?? "账户"
            let to = targetAccount?.name ?? "账户"
            parts.append("\(from) → \(to)")
        } else if let account {
            parts.append(account.name)
        }
        if !entry.note.isEmpty {
            parts.append(entry.note)
        }
        return parts.joined(separator: " · ")
    }

    private var amountText: String {
        switch entry.kind {
        case .expense: return "-" + Money.format(entry.amountMinor)
        case .income: return "+" + Money.format(entry.amountMinor)
        case .transfer: return Money.format(entry.amountMinor)
        }
    }

    private var amountColor: Color {
        switch entry.kind {
        case .expense: return .primary
        case .income: return Theme.income
        case .transfer: return Theme.sky
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(emoji: displayEmoji, colorHex: displayColor)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(amountText)
                    .font(.amount(16))
                    .foregroundStyle(amountColor)
                Text(timeText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
        }
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }

    private var timeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: entry.date)
    }
}

struct DayHeaderView: View {
    let day: EntryDay

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter
    }()

    private var title: String {
        if Calendar.current.isDateInToday(day.day) {
            return "今天 · " + Self.formatter.string(from: day.day)
        }
        if Calendar.current.isDateInYesterday(day.day) {
            return "昨天 · " + Self.formatter.string(from: day.day)
        }
        return Self.formatter.string(from: day.day)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
            Spacer()
            if day.expenseMinor > 0 {
                Text("支出 " + Money.format(day.expenseMinor))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            if day.incomeMinor > 0 {
                Text("收入 " + Money.format(day.incomeMinor))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.income)
            }
        }
        .textCase(nil)
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }
}
