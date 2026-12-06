import SwiftUI
import UIKit

struct AppShellView: View {
    @State private var navigation = AppNavigationModel.shared
    @State private var bridge = CommandBridge.shared
    @State private var taskRuns = ScheduledTaskRunStore.shared
    @State private var lifecycle = AppLifecycleCoordinator()

    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(AssistantViewModel.self) private var assistant
    @Environment(\.scenePhase) private var scenePhase

    private let commands = AppCommandRouter()

    var body: some View {
        PresentationHost(navigation: navigation) {
            TabView(selection: selectedTabBinding) {
                DashboardView()
                    .tabItem { Label("今天", systemImage: "sun.max.fill") }
                    .tag(AppTab.home)
                    .badge(taskRuns.unreadCount)

                AssistantView()
                    .tabItem { Label("鲸鱼", systemImage: "bubble.left.and.bubble.right.fill") }
                    .tag(AppTab.assistant)

                DiscoverView()
                    .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
                    .tag(AppTab.discover)

                NotesView()
                    .tabItem { Label("足迹", systemImage: "note.text") }
                    .tag(AppTab.notes)
            }
            .background {
                TabBarReselectObserver { index in
                    let tabs = AppTab.allCases
                    guard tabs.indices.contains(index), tabs[index] == navigation.selectedTab else {
                        return
                    }
                    navigation.send(.reselectTab)
                }
                .frame(width: 0, height: 0)
            }
            .onChange(of: navigation.selectedTab) { _, _ in
                hideKeyboard()
            }
            .toolbarBackground(.ultraThinMaterial, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .tint(Theme.accent)
            .sensoryFeedback(.selection, trigger: navigation.selectedTab)
        }
        .preferredColorScheme(preferredScheme)
        .task {
            routePendingCommand()
            await lifecycle.start(
                settings: settings,
                todos: todos,
                diary: diary,
                assistant: assistant
            )
        }
        .task(id: scenePhase) {
            await lifecycle.runActiveLoop(
                scenePhase: scenePhase,
                settings: settings,
                todos: todos,
                diary: diary,
                assistant: assistant
            )
        }
        .onChange(of: bridge.pending) { _, _ in
            routePendingCommand()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await lifecycle.sceneBecameActive(
                    settings: settings,
                    todos: todos,
                    diary: diary,
                    assistant: assistant
                )
            }
        }
    }

    private var selectedTabBinding: Binding<AppTab> {
        Binding(
            get: { navigation.selectedTab },
            set: { navigation.send(.selectTab($0)) }
        )
    }

    private var preferredScheme: ColorScheme? {
        AppearanceOverride.forced ?? settings.appearance.colorScheme
    }

    private func routePendingCommand() {
        guard let command = bridge.pending else { return }
        let remaining = commands.route(
            command,
            navigation: navigation,
            diary: diary,
            todos: todos
        )
        if remaining != bridge.pending {
            bridge.pending = remaining
        }
    }
}
