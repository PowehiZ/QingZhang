import SwiftUI

@main
struct QingZhangApp: App {
    @State private var store: LedgerStore

    init() {
        let isDemo = ProcessInfo.processInfo.arguments.contains("-demo")
        _store = State(initialValue: LedgerStore(demo: isDemo))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.accent)
                .preferredColorScheme(store.document.settings.appearance.colorScheme)
        }
    }
}

enum RootTab: Hashable {
    case records
    case stats
    case budget
    case settings
}

struct RootView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: RootTab
    @State private var locked = false
    @State private var unlockRequested = false

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let initial: RootTab
        if arguments.contains("-tab-stats") {
            initial = .stats
        } else if arguments.contains("-tab-budget") {
            initial = .budget
        } else if arguments.contains("-tab-settings") {
            initial = .settings
        } else {
            initial = .records
        }
        _tab = State(initialValue: initial)
    }

    var body: some View {
        ZStack {
            TabView(selection: $tab) {
                RecordsView()
                    .tag(RootTab.records)
                    .tabItem { Label("明细", systemImage: "list.bullet.rectangle.portrait") }

                StatsView()
                    .tag(RootTab.stats)
                    .tabItem { Label("统计", systemImage: "chart.bar.xaxis") }

                BudgetView()
                    .tag(RootTab.budget)
                    .tabItem { Label("预算", systemImage: "target") }

                SettingsView()
                    .tag(RootTab.settings)
                    .tabItem { Label("设置", systemImage: "gearshape") }
            }

            if locked {
                LockScreen {
                    lock()
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .task {
            if store.document.settings.enableBiometricLock {
                locked = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && store.document.settings.enableBiometricLock {
                locked = true
            }
        }
    }

    private func lock() {
        Task {
            let success = await BiometricGate.authenticate()
            if success {
                withAnimation(.easeOut(duration: 0.25)) {
                    locked = false
                }
            }
        }
    }
}
