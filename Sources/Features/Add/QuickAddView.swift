import SwiftUI
import UIKit

struct QuickAddView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let existing: LedgerEntry?

    @State private var kind: EntryKind
    @State private var amountText: String
    @State private var categoryID: UUID?
    @State private var accountID: UUID?
    @State private var targetAccountID: UUID?
    @State private var date: Date
    @State private var note: String
    @State private var didPrepare = false

    init(existing: LedgerEntry? = nil, defaultDate: Date = Date()) {
        self.existing = existing
        _kind = State(initialValue: existing?.kind ?? .expense)
        _amountText = State(initialValue: existing.map { Money.plainInput($0.amountMinor) } ?? "")
        _categoryID = State(initialValue: existing?.categoryID)
        _accountID = State(initialValue: existing?.accountID)
        _targetAccountID = State(initialValue: existing?.targetAccountID)
        _date = State(initialValue: existing?.date ?? defaultDate)
        _note = State(initialValue: existing?.note ?? "")
    }

    private var categories: [LedgerCategory] {
        store.categories(kind: kind)
    }

    private var amountColor: Color {
        switch kind {
        case .expense: return Theme.expense
        case .income: return Theme.income
        case .transfer: return Theme.sky
        }
    }

    private var canSubmit: Bool {
        guard (Money.parse(amountText) ?? 0) > 0, accountID != nil else { return false }
        if kind == .transfer {
            guard let targetAccountID else { return false }
            return targetAccountID != accountID
        }
        return true
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                VStack(spacing: 10) {
                    kindPicker

                    ScrollView {
                        VStack(spacing: 14) {
                            amountPanel
                            metaPanel
                            if kind == .transfer {
                                transferPanel
                            } else {
                                categoryPanel
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 6)
                    }
                    .scrollIndicators(.hidden)

                    AmountKeypad(
                        text: $amountText,
                        canSubmit: canSubmit,
                        tint: amountColor,
                        onDone: save
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                }
                .padding(.top, 6)
            }
            .navigationTitle(existing == nil ? "记一笔" : "编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .onAppear(perform: prepareIfNeeded)
    }

    private var kindPicker: some View {
        Picker("类型", selection: $kind) {
            ForEach([EntryKind.expense, .income, .transfer]) { item in
                Text(item.title).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 20)
        .onChange(of: kind) { _, newKind in
            if newKind == .transfer {
                categoryID = nil
                let accounts = store.accounts()
                if targetAccountID == nil || targetAccountID == accountID {
                    targetAccountID = accounts.first { $0.id != accountID }?.id
                }
            } else {
                if let current = categoryID,
                   let category = store.document.categories.first(where: { $0.id == current }),
                   category.kind == newKind {
                    return
                }
                categoryID = store.categories(kind: newKind).first?.id
            }
        }
    }

    private var amountPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("金额")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(date, format: .dateTime.month().day())
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.document.settings.currencySymbol)
                    .font(.display(26))
                    .foregroundStyle(.secondary)
                Text(amountText.isEmpty ? "0.00" : amountText)
                    .font(.amount(46, weight: .bold))
                    .foregroundStyle(amountText.isEmpty ? Color.secondary.opacity(0.45) : amountColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private var categoryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "分类")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 10) {
                ForEach(categories) { category in
                    Button {
                        categoryID = category.id
                    } label: {
                        let selected = categoryID == category.id
                        VStack(spacing: 4) {
                            Text(category.emoji)
                                .font(.system(size: 17))
                                .frame(width: 42, height: 42)
                                .background(
                                    Circle()
                                        .fill(
                                            selected
                                                ? Color(hex: category.colorHex).opacity(0.92)
                                                : Color(hex: category.colorHex).opacity(0.14)
                                        )
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? Color.white.opacity(0.55) : Color.clear,
                                            lineWidth: 1.5
                                        )
                                )
                                .shadow(
                                    color: selected ? Color(hex: category.colorHex).opacity(0.45) : .clear,
                                    radius: 9,
                                    x: 0,
                                    y: 4
                                )
                            Text(category.name)
                                .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var transferPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "转账到")
            HStack(spacing: 10) {
                accountMenu(title: "从", selection: $accountID, excluded: targetAccountID)
                Image(systemName: "arrow.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
                accountMenu(title: "到", selection: $targetAccountID, excluded: accountID)
            }
        }
    }

    private var metaPanel: some View {
        VStack(spacing: 0) {
            metaRow("账户") {
                accountPicker(selection: $accountID, excluded: nil)
            }
            Divider().opacity(0.35)
            metaRow("日期") {
                DatePicker(
                    "日期",
                    selection: $date,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.compact)
            }
            Divider().opacity(0.35)
            metaRow("备注") {
                TextField("写点什么…", text: $note)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 14))
                    .submitLabel(.done)
            }
        }
        .padding(.horizontal, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6)
        )
    }

    private func metaRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            content()
        }
        .padding(.vertical, 9)
    }

    private func accountMenu(title: String, selection: Binding<UUID?>, excluded: UUID?) -> some View {
        let accounts = store.accounts()
        let current = accounts.first { $0.id == selection.wrappedValue }
        return Menu {
            ForEach(accounts.filter { $0.id != excluded }) { account in
                Button {
                    selection.wrappedValue = account.id
                } label: {
                    Text("\(account.emoji) \(account.name)")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(current?.emoji ?? "💳")
                        .font(.system(size: 15))
                    Text(current?.name ?? "选择")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6)
            )
        }
    }

    private func accountPicker(selection: Binding<UUID?>, excluded: UUID?) -> some View {
        let accounts = store.accounts()
        let current = accounts.first { $0.id == selection.wrappedValue }
        return Menu {
            ForEach(accounts.filter { $0.id != excluded }) { account in
                Button {
                    selection.wrappedValue = account.id
                } label: {
                    Text("\(account.emoji) \(account.name)")
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(current?.emoji ?? "💳")
                Text(current?.name ?? "选择账户")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
        }
    }

    private func prepareIfNeeded() {
        guard !didPrepare else { return }
        didPrepare = true
        let accounts = store.accounts()
        if accountID == nil {
            accountID = accounts.first?.id
        }
        if kind == .transfer {
            if targetAccountID == nil || targetAccountID == accountID {
                targetAccountID = accounts.first { $0.id != accountID }?.id
            }
        } else if categoryID == nil {
            categoryID = store.categories(kind: kind).first?.id
        }
    }

    private func save() {
        guard let minor = Money.parse(amountText), minor > 0 else { return }
        guard let accountID else { return }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedCategory = kind == .transfer ? nil : categoryID
        let resolvedTarget = kind == .transfer ? targetAccountID : nil

        if var updated = existing {
            updated.kind = kind
            updated.amountMinor = minor
            updated.categoryID = resolvedCategory
            updated.accountID = accountID
            updated.targetAccountID = resolvedTarget
            updated.date = date
            updated.note = trimmedNote
            store.update(updated)
        } else {
            store.add(
                LedgerEntry(
                    kind: kind,
                    amountMinor: minor,
                    categoryID: resolvedCategory,
                    accountID: accountID,
                    targetAccountID: resolvedTarget,
                    date: date,
                    note: trimmedNote
                )
            )
        }

        if store.document.settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        dismiss()
    }
}

struct AmountKeypad: View {
    @Binding var text: String
    var canSubmit: Bool
    var tint: Color
    var onDone: () -> Void

    private let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "⌫"]]

    var body: some View {
        HStack(spacing: 10) {
            VStack(spacing: 8) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self) { key in
                            keyButton(key)
                        }
                    }
                }
            }

            Button(action: onDone) {
                VStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 19, weight: .bold))
                    Text("完成")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
                .frame(width: 78)
                .frame(maxHeight: .infinity)
                .foregroundStyle(canSubmit ? Color.white : Color.secondary)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            canSubmit
                                ? AnyShapeStyle(
                                    LinearGradient(
                                        colors: [tint, tint.opacity(0.72)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                : AnyShapeStyle(Color.primary.opacity(0.10))
                        )
                }
                .shadow(color: canSubmit ? tint.opacity(0.35) : .clear, radius: 14, x: 0, y: 6)
            }
            .buttonStyle(PressableKeyStyle())
            .disabled(!canSubmit)
        }
        .frame(height: 208)
    }

    private func keyButton(_ key: String) -> some View {
        Button {
            press(key)
        } label: {
            Group {
                if key == "⌫" {
                    Image(systemName: "delete.left")
                        .font(.system(size: 20, weight: .medium))
                } else {
                    Text(key)
                        .font(.system(size: 23, weight: .medium, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
            )
        }
        .buttonStyle(PressableKeyStyle())
    }

    private func press(_ key: String) {
        if key == "⌫" {
            if !text.isEmpty {
                text.removeLast()
            }
            return
        }

        if key == "." {
            guard !text.contains(".") else { return }
            text = text.isEmpty ? "0." : text + "."
            return
        }

        if let dot = text.firstIndex(of: ".") {
            let fractionCount = text.distance(from: text.index(after: dot), to: text.endIndex)
            guard fractionCount < 2 else { return }
        } else {
            let integerCount = text.hasPrefix("0") ? text.count - 1 : text.count
            guard integerCount < 7 else { return }
        }

        if text == "0" {
            text = key
        } else {
            text += key
        }
    }
}

struct PressableKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.78 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
