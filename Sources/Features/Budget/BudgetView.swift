import SwiftUI

struct BudgetView: View {
    @Environment(LedgerStore.self) private var store
    @State private var month = Date()
    @State private var showCalendar = false
    @State private var editorTarget: BudgetEditorTarget?

    private var interval: DateInterval { LedgerMath.monthInterval(for: month) }

    private var totalBudget: LedgerBudget? {
        store.document.budgets.first { $0.isTotal }
    }

    private var spentTotal: Int64 {
        LedgerMath.totalExpense(entries: store.document.entries, interval: interval)
    }

    private var categoryBudgets: [BudgetRow] {
        store.document.budgets.compactMap { budget in
            guard let categoryID = budget.categoryID,
                  let category = store.document.category(id: categoryID),
                  category.kind == .expense else { return nil }
            return BudgetRow(budget: budget, category: category)
        }
        .sorted { $0.category.sortIndex < $1.category.sortIndex }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    totalCard
                    categoryCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.bottom, 92, for: .scrollContent)
        }
        .background(AppBackground())
        .sheet(item: $editorTarget) { target in
            BudgetEditorView(existing: target.budget)
        }
        .sheet(isPresented: $showCalendar) {
            MonthCalendarSheet(initialMonth: month, selectedDay: nil, allowsDaySelection: false) { date, _ in
                month = LedgerMath.monthInterval(for: date).start
            }
        }
    }

    private var header: some View {
        HStack {
            Text("预算")
                .font(.display(26))
            Spacer()
            MonthSwitcher(month: $month, onTapTitle: { showCalendar = true })
            Button {
                editorTarget = BudgetEditorTarget(budget: nil)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(.leading, 6)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private var totalCard: some View {
        VStack(spacing: 16) {
            HStack {
                SectionLabel(text: "本月总预算")
                Spacer()
                Button(totalBudget == nil ? "设置" : "修改") {
                    editorTarget = BudgetEditorTarget(budget: totalBudget)
                }
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.accentDeep)
                .buttonStyle(.plain)
            }

            if let totalBudget {
                let progress = LedgerMath.budgetProgress(limit: totalBudget.amountMinor, spent: spentTotal)
                let remaining = totalBudget.amountMinor - spentTotal
                HStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.07), lineWidth: 14)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                AngularGradient(
                                    colors: [Theme.accent, Theme.gold, Theme.accent],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 14, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))

                        VStack(spacing: 2) {
                            Text(remaining >= 0 ? "剩余" : "超支")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text(Money.format(abs(remaining)))
                                .font(.amount(17, weight: .bold))
                                .foregroundStyle(remaining >= 0 ? .primary : Theme.expense)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                    .frame(width: 132, height: 132)

                    VStack(alignment: .leading, spacing: 12) {
                        infoRow(title: "预算", value: Money.format(totalBudget.amountMinor))
                        infoRow(title: "已花", value: Money.format(spentTotal), tint: Theme.expense)
                        infoRow(title: "使用率", value: String(format: "%.0f%%", progress * 100))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                EmptyStateView(
                    symbol: "target",
                    title: "还没有设置预算",
                    message: "给每个月定一个花钱上限，超支前会先看到提醒。",
                    actionTitle: "设置总预算",
                    action: { editorTarget = BudgetEditorTarget(budget: nil) }
                )
            }
        }
        .padding(18)
        .glassCard()
    }

    private func infoRow(title: String, value: String, tint: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.amount(15, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionLabel(text: "分类预算")
                Spacer()
                Text("\(categoryBudgets.count) 项")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            if categoryBudgets.isEmpty {
                EmptyStateView(
                    symbol: "square.stack.3d.up",
                    title: "没有分类预算",
                    message: "给餐饮、购物这类容易超支的分类单独设额度。",
                    actionTitle: "新增分类预算",
                    action: { editorTarget = BudgetEditorTarget(budget: nil) }
                )
            } else {
                ForEach(categoryBudgets) { item in
                    let spent = LedgerMath.spent(categoryID: item.category.id, entries: store.document.entries, interval: interval)
                    Button {
                        editorTarget = BudgetEditorTarget(budget: item.budget)
                    } label: {
                        categoryRow(budget: item.budget, category: item.category, spent: spent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private func categoryRow(budget: LedgerBudget, category: LedgerCategory, spent: Int64) -> some View {
        let progress = LedgerMath.budgetProgress(limit: budget.amountMinor, spent: spent)
        let over = spent > budget.amountMinor
        return HStack(spacing: 12) {
            IconBadge(emoji: category.emoji, colorHex: category.colorHex, size: 38)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(category.name)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("\(Money.format(spent)) / \(Money.format(budget.amountMinor))")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(over ? Theme.expense : .secondary)
                }
                ProgressBarView(
                    progress: progress,
                    tint: over ? Theme.expense : Color(hex: category.colorHex),
                    height: 6
                )
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

struct BudgetEditorTarget: Identifiable {
    let id = UUID()
    let budget: LedgerBudget?
}

struct BudgetRow: Identifiable {
    let budget: LedgerBudget
    let category: LedgerCategory

    var id: UUID { budget.id }
}

struct BudgetEditorView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let existing: LedgerBudget?

    @State private var scope: UUID?
    @State private var amountText: String
    @State private var didPrepare = false

    init(existing: LedgerBudget?) {
        self.existing = existing
        _scope = State(initialValue: existing?.categoryID)
        _amountText = State(initialValue: existing.map { Money.plainInput($0.amountMinor) } ?? "")
    }

    private var expenseCategories: [LedgerCategory] {
        store.categories(kind: .expense)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("范围", selection: $scope) {
                        Text("总预算（所有支出）").tag(Optional<UUID>.none)
                        ForEach(expenseCategories) { category in
                            Text("\(category.emoji) \(category.name)").tag(Optional(category.id))
                        }
                    }
                } header: {
                    Text("预算范围")
                }

                Section {
                    HStack(spacing: 6) {
                        Text(store.document.settings.currencySymbol)
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.amount(20, weight: .semibold))
                    }
                } header: {
                    Text("每个月额度")
                } footer: {
                    Text("预算按月重复，不会影响历史月份。")
                }

                if existing != nil {
                    Section {
                        Button("删除这条预算", role: .destructive) {
                            if let existing {
                                store.removeBudget(id: existing.id)
                            }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "新增预算" : "编辑预算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled((Money.parse(amountText) ?? 0) <= 0)
                }
            }
        }
        .onAppear {
            guard !didPrepare else { return }
            didPrepare = true
        }
    }

    private func save() {
        guard let amount = Money.parse(amountText), amount > 0 else { return }
        let budget = LedgerBudget(
            id: existing?.id ?? UUID(),
            categoryID: scope,
            amountMinor: amount
        )
        store.upsertBudget(budget)
        dismiss()
    }
}
