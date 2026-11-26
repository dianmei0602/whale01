import SwiftUI
import Foundation

struct RootView: View {
    enum Tab: String, Hashable {
        case home
        case todos
        case discover
        case assistant
        case music
    }

    @State private var selection: Tab = RootView.initialTab

    // 允许 `-startTab assistant` 直接打开指定页签，方便截图与调试
    private static var initialTab: Tab {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startTab"),
           arguments.index(after: index) < arguments.endIndex,
           let tab = Tab(rawValue: arguments[arguments.index(after: index)]) {
            return tab
        }
        return .home
    }

    var body: some View {
        TabView(selection: $selection) {
            DashboardView()
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(Tab.home)

            TodoListView()
                .tabItem { Label("待办", systemImage: "checklist") }
                .tag(Tab.todos)

            DiscoverView()
                .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
                .tag(Tab.discover)

            AssistantView()
                .tabItem { Label("助手", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(Tab.assistant)

            MusicView()
                .tabItem { Label("音乐", systemImage: "music.note") }
                .tag(Tab.music)
        }
        .toolbarBackground(Theme.card, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(Theme.accent)
        .sensoryFeedback(.selection, trigger: selection)
    }
}