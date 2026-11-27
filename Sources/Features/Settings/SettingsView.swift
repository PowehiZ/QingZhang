import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(LedgerStore.self) private var store

    @State private var showCSV = false
    @State private var showBackup = false
    @State private var importRequest: ImportRequest?
    @State private var showClearConfirm = false
    @State private var csvDocument: TextFileDocument?
    @State private var backupDocument: TextFileDocument?
    @State private var alertText = ""
    @State private var showAlert = false

    private enum ImportRequest: String, Identifiable {
        case backup
        case csv

        var id: String { rawValue }

        var title: String {
            switch self {
            case .backup: return "从备份恢复"
            case .csv: return "导入 CSV 账单"
            }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                appearanceSection
                bookSection
                organizeSection
                securitySection
                dataSection
                aboutSection
            }
            .listStyle(.insetGrouped)
            .buttonStyle(.plain)
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, 96, for: .scrollContent)
            .background(AppBackground())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .fileExporter(
                isPresented: $showCSV,
                document: csvDocument,
                contentType: .commaSeparatedText,
                defaultFilename: exportName(prefix: "轻账账单", suffix: "csv")
            ) { result in
                if case .failure(let error) = result {
                    present("导出失败：\(error.localizedDescription)")
                }
            }
            .fileExporter(
                isPresented: $showBackup,
                document: backupDocument,
                contentType: .json,
                defaultFilename: exportName(prefix: "轻账备份", suffix: "json")
            ) { result in
                if case .failure(let error) = result {
                    present("导出失败：\(error.localizedDescription)")
                }
            }
            .sheet(item: $importRequest) { request in
                DocumentPicker { url in
                    importRequest = nil
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        handleImport(url: url, request: request)
                    }
                }
                .ignoresSafeArea()
            }
            .confirmationDialog(
                "清空所有流水？",
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button("清空 \(store.document.entries.count) 笔记录", role: .destructive) {
                    store.clearAllEntries()
                    present("已清空所有流水，分类与账户仍保留。")
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("这个操作不可撤销，建议先导出备份。")
            }
            .alert("提示", isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertText)
            }
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker("外观", selection: Binding(
                get: { store.document.settings.appearance },
                set: { store.setAppearance($0) }
            )) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
        } header: {
            SectionLabel(text: "外观")
        } footer: {
            Text("「跟随系统」会随 iOS 的浅色/深色自动切换，也可以固定成其中一种。")
        }
    }

    private var bookSection: some View {
        Section {
            HStack(spacing: 12) {
                SettingsIcon(symbol: "book.closed.fill", colorHex: "#29D6A3")
                TextField(
                    "账本名称",
                    text: Binding(
                        get: { store.document.settings.bookName },
                        set: { store.setBookName($0) }
                    )
                )
                .font(.system(size: 16, weight: .semibold, design: .rounded))
            }
            .padding(.vertical, 2)
        } header: {
            SectionLabel(text: "账本")
        } footer: {
            Text("名称会显示在明细页顶部。")
        }
    }

    private var organizeSection: some View {
        Section {
            NavigationLink {
                CategoryManagerView()
            } label: {
                SettingsRow(
                    symbol: "square.grid.2x2.fill",
                    colorHex: "#E879F9",
                    title: "分类管理",
                    detail: "\(store.document.categories.count) 个"
                )
            }

            NavigationLink {
                AccountManagerView()
            } label: {
                SettingsRow(
                    symbol: "creditcard.fill",
                    colorHex: "#5B8DEF",
                    title: "账户管理",
                    detail: "\(store.document.accounts.count) 个"
                )
            }
        } header: {
            SectionLabel(text: "记账")
        }
    }

    private var securitySection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { store.document.settings.enableBiometricLock },
                set: { store.setBiometricLock($0) }
            )) {
                SettingsRow(
                    symbol: "faceid",
                    colorHex: "#29D6A3",
                    title: "面容 ID 解锁",
                    detail: BiometricGate.isAvailable ? "每次打开前验证" : "当前设备不可用"
                )
            }
            .tint(Theme.accent)
            .disabled(!BiometricGate.isAvailable)
        } header: {
            SectionLabel(text: "安全")
        } footer: {
            Text("开启后，从后台回到账本需要先通过面容 ID。")
        }
    }

    private var dataSection: some View {
        Section {
            Button {
                exportCSV()
            } label: {
                SettingsRow(
                    symbol: "tablecells",
                    colorHex: "#F5B942",
                    title: "导出 CSV 账单",
                    detail: "\(store.document.entries.count) 笔"
                )
            }

            Button {
                exportBackup()
            } label: {
                SettingsRow(
                    symbol: "arrow.down.doc.fill",
                    colorHex: "#5B8DEF",
                    title: "导出 JSON 备份",
                    detail: "含分类与预算"
                )
            }

            Button {
                importRequest = .csv
            } label: {
                SettingsRow(
                    symbol: "square.and.arrow.down.on.square",
                    colorHex: "#38BDF8",
                    title: "导入 CSV 账单",
                    detail: "微信 / 支付宝"
                )
            }

            Button {
                importRequest = .backup
            } label: {
                SettingsRow(
                    symbol: "arrow.up.doc.fill",
                    colorHex: "#A78BFA",
                    title: "从备份恢复",
                    detail: "覆盖当前数据"
                )
            }

            Button(role: .destructive) {
                showClearConfirm = true
            } label: {
                SettingsRow(
                    symbol: "trash.fill",
                    colorHex: "#FF6B5A",
                    title: "清空所有流水",
                    detail: "保留分类",
                    destructive: true
                )
            }
            .disabled(store.document.entries.isEmpty)
        } header: {
            SectionLabel(text: "数据")
        } footer: {
            Text("所有数据只写入本机的 Application Support 目录，不联网、不上传。")
        }
    }

    private var aboutSection: some View {
        Section {
            HStack {
                SettingsIcon(symbol: "leaf.fill", colorHex: "#29D6A3")
                VStack(alignment: .leading, spacing: 2) {
                    Text("轻账")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text("本地优先的极简记账")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 2)

            HStack {
                Text("版本")
                    .font(.system(size: 14))
                Spacer()
                Text(AppInfo.fingerprint)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }

            HStack {
                Text("桌面小组件")
                    .font(.system(size: 14))
                Spacer()
                Text(WidgetBridge.isContainerAvailable ? "数据共享已开启" : "需要 App Group 权限")
                    .font(.system(size: 11))
                    .foregroundStyle(WidgetBridge.isContainerAvailable ? Theme.accent : .secondary)
            }

            HStack {
                Text("备份文件")
                    .font(.system(size: 14))
                Spacer()
                Text("iOS 26+ · arm64")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        } header: {
            SectionLabel(text: "关于")
        } footer: {
            Text("版本号里的 hash 与 run 号对应 GitHub Actions 的构建记录，方便确认装的是哪一次。")
        }
    }

    private func exportCSV() {
        csvDocument = TextFileDocument(text: store.csvText())
        showCSV = true
    }

    private func exportBackup() {
        do {
            let data = try store.backupData()
            backupDocument = TextFileDocument(text: String(decoding: data, as: UTF8.self))
            showBackup = true
        } catch {
            present("导出失败：\(error.localizedDescription)")
        }
    }

    private func handleImport(url: URL, request: ImportRequest) {
        switch request {
        case .backup:
            importBackup(from: url)
        case .csv:
            importCSV(from: url)
        }
    }

    private func importBackup(from url: URL) {
        do {
            let data = try TextFileReader.readData(url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let document = try decoder.decode(LedgerDocument.self, from: data)
            store.replaceAll(with: document)
            present("导入成功：\(document.entries.count) 笔记录，\(document.categories.count) 个分类。")
        } catch {
            present("导入失败：这不是有效的轻账备份文件。")
        }
    }

    private func importCSV(from url: URL) {
        do {
            let text = try TextFileReader.read(url)
            let result = BillImporter.parse(text: text, document: store.document)
            let imported = store.importEntries(result.entries)
            if imported == 0 {
                present("没有导入任何记录。\n\(result.message)")
            } else {
                present("已导入 \(imported) 笔。\n\(result.message)")
            }
        } catch {
            present("读取文件失败：\(error.localizedDescription)")
        }
    }

    private func exportName(prefix: String, suffix: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        return "\(prefix)-\(formatter.string(from: Date())).\(suffix)"
    }

    private func present(_ text: String) {
        alertText = text
        showAlert = true
    }
}

struct SettingsIcon: View {
    let symbol: String
    let colorHex: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(Color(hex: colorHex), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct SettingsRow: View {
    let symbol: String
    let colorHex: String
    let title: String
    let detail: String
    var destructive: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            SettingsIcon(symbol: symbol, colorHex: colorHex)
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(destructive ? Theme.expense : .primary)
            Spacer(minLength: 8)
            Text(detail)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 2)
    }
}

struct CategoryEditorTarget: Identifiable {
    let id = UUID()
    let category: LedgerCategory?
}

struct CategoryManagerView: View {
    @Environment(LedgerStore.self) private var store
    @State private var kind: EntryKind = .expense
    @State private var editing: CategoryEditorTarget?

    private var categories: [LedgerCategory] {
        store.categories(kind: kind)
    }

    var body: some View {
        List {
            Section {
                Picker("类型", selection: $kind) {
                    Text("支出").tag(EntryKind.expense)
                    Text("收入").tag(EntryKind.income)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                ForEach(categories) { category in
                    Button {
                        editing = CategoryEditorTarget(category: category)
                    } label: {
                        HStack(spacing: 12) {
                            IconBadge(emoji: category.emoji, colorHex: category.colorHex, size: 36)
                            Text(category.name)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.deleteCategory(id: category.id)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            } footer: {
                Text("删除分类后，这个分类下的流水会变成「未分类」；每种类型至少保留一个分类。")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("分类管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editing = CategoryEditorTarget(category: nil)
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editing) { target in
            CategoryEditorView(existing: target.category, kind: kind)
        }
    }
}

struct CategoryEditorView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let existing: LedgerCategory?
    let kind: EntryKind

    @State private var name: String
    @State private var emoji: String
    @State private var colorHex: String

    private let emojiOptions = ["🍜", "🍔", "☕️", "🚇", "🚕", "🛍️", "🏠", "🎮", "💊", "📚", "🎁", "✈️", "🐱", "💡", "💼", "💰", "🎉", "📈", "🧾", "✨"]
    private let colorOptions = ["#FF8A5B", "#FF6B5A", "#F5B942", "#29D6A3", "#38BDF8", "#5B8DEF", "#A78BFA", "#E879F9", "#FB7185", "#94A3B8"]

    init(existing: LedgerCategory?, kind: EntryKind) {
        self.existing = existing
        self.kind = kind
        _name = State(initialValue: existing?.name ?? "")
        _emoji = State(initialValue: existing?.emoji ?? "✨")
        _colorHex = State(initialValue: existing?.colorHex ?? "#29D6A3")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(emoji)
                            .font(.system(size: 26))
                            .frame(width: 48, height: 48)
                            .background(Color(hex: colorHex).opacity(0.18), in: Circle())
                        TextField("分类名称", text: $name)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                    }
                    .padding(.vertical, 4)
                }

                Section("选择图标") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(emojiOptions, id: \.self) { option in
                            Button {
                                emoji = option
                            } label: {
                                Text(option)
                                    .font(.system(size: 22))
                                    .frame(width: 46, height: 46)
                                    .background(
                                        Circle().fill(emoji == option ? Color(hex: colorHex).opacity(0.25) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("选择颜色") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 12) {
                        ForEach(colorOptions, id: \.self) { option in
                            Button {
                                colorHex = option
                            } label: {
                                Circle()
                                    .fill(Color(hex: option))
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Circle().strokeBorder(
                                            colorHex == option ? Color.primary.opacity(0.55) : Color.clear,
                                            lineWidth: 2.5
                                        )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Text(kind == .expense ? "该分类会出现在「支出」记账里。" : "该分类会出现在「收入」记账里。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(existing == nil ? "新建分类" : "编辑分类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if var updated = existing {
            updated.name = trimmed
            updated.emoji = emoji
            updated.colorHex = colorHex
            store.updateCategory(updated)
        } else {
            store.addCategory(
                LedgerCategory(
                    name: trimmed,
                    emoji: emoji,
                    colorHex: colorHex,
                    kind: kind
                )
            )
        }
        dismiss()
    }
}

struct AccountEditorTarget: Identifiable {
    let id = UUID()
    let account: LedgerAccount?
}

struct AccountManagerView: View {
    @Environment(LedgerStore.self) private var store
    @State private var editing: AccountEditorTarget?

    private var accounts: [LedgerAccount] {
        store.accounts(includeArchived: true)
    }

    private var balances: [UUID: Int64] {
        LedgerMath.accountBalances(accounts: accounts, entries: store.document.entries)
    }

    var body: some View {
        List {
            Section {
                ForEach(accounts) { account in
                    Button {
                        editing = AccountEditorTarget(account: account)
                    } label: {
                        HStack(spacing: 12) {
                            IconBadge(emoji: account.emoji, colorHex: account.colorHex, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.name)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text("初始 \(Money.format(account.initialMinor))")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Money.format(balances[account.id] ?? 0))
                                .font(.amount(13, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.deleteAccount(id: account.id)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            } footer: {
                Text("删除账户后，它的流水会转移到剩下的第一个账户；至少保留一个账户。余额 = 初始余额 + 收入 − 支出。")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("账户管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editing = AccountEditorTarget(account: nil)
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editing) { target in
            AccountEditorView(existing: target.account)
        }
    }
}

struct AccountEditorView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let existing: LedgerAccount?

    @State private var name: String
    @State private var emoji: String
    @State private var colorHex: String
    @State private var initialText: String

    private let emojiOptions = ["💵", "💳", "💚", "💙", "🏦", "📱", "🪙", "🐷"]
    private let colorOptions = ["#29D6A3", "#3ECF6F", "#5B8DEF", "#A78BFA", "#F5B942", "#FF8A5B", "#FB7185", "#94A3B8"]

    init(existing: LedgerAccount?) {
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _emoji = State(initialValue: existing?.emoji ?? "💳")
        _colorHex = State(initialValue: existing?.colorHex ?? "#29D6A3")
        _initialText = State(initialValue: existing.map { Money.plainInput($0.initialMinor) } ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(emoji)
                            .font(.system(size: 26))
                            .frame(width: 48, height: 48)
                            .background(Color(hex: colorHex).opacity(0.18), in: Circle())
                        TextField("账户名称", text: $name)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    HStack(spacing: 6) {
                        Text(store.document.settings.currencySymbol)
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $initialText)
                            .keyboardType(.decimalPad)
                    }
                } header: {
                    Text("初始余额")
                } footer: {
                    Text("只影响账户余额的起点，不计入收支统计。")
                }

                Section("选择图标") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(emojiOptions, id: \.self) { option in
                            Button {
                                emoji = option
                            } label: {
                                Text(option)
                                    .font(.system(size: 22))
                                    .frame(width: 48, height: 48)
                                    .background(
                                        Circle().fill(emoji == option ? Color(hex: colorHex).opacity(0.25) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("选择颜色") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                        ForEach(colorOptions, id: \.self) { option in
                            Button {
                                colorHex = option
                            } label: {
                                Circle()
                                    .fill(Color(hex: option))
                                    .frame(width: 42, height: 42)
                                    .overlay(
                                        Circle().strokeBorder(
                                            colorHex == option ? Color.primary.opacity(0.55) : Color.clear,
                                            lineWidth: 2.5
                                        )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(existing == nil ? "新建账户" : "编辑账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let initial = Money.parse(initialText) ?? 0

        if var updated = existing {
            updated.name = trimmed
            updated.emoji = emoji
            updated.colorHex = colorHex
            updated.initialMinor = initial
            store.updateAccount(updated)
        } else {
            store.addAccount(
                LedgerAccount(
                    name: trimmed,
                    emoji: emoji,
                    colorHex: colorHex,
                    initialMinor: initial
                )
            )
        }
        dismiss()
    }
}
