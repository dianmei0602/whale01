import SwiftUI
import Foundation

struct RootView: View {
    @State private var router = AppRouter.shared

    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.tab) {
            DashboardView()
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(AppTab.home)

            AssistantView()
                .tabItem { Label("助手", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(AppTab.assistant)

            DiscoverView()
                .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.discover)

            NotesView()
                .tabItem { Label("记事", systemImage: "note.text") }
                .tag(AppTab.notes)
        }
        .toolbarBackground(Theme.card, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(Theme.accent)
        .sensoryFeedback(.selection, trigger: router.tab)
        .task {
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
        }
        .onChange(of: scenePhase, initial: false) { _, phase in
            guard phase == .active else { return }
            Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
        }
    }
}
