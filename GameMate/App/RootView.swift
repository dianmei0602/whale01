import SwiftUI
import Foundation

struct RootView: View {
    enum Tab: String, Hashable {
        case home
        case todos
        case news
        case ranks
        case music
    }

    @State private var selection: Tab = RootView.initialTab

    // 允许 `-startTab news` 直接打开指定页签，方便截图与调试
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

            NewsView()
                .tabItem { Label("资讯", systemImage: "newspaper.fill") }
                .tag(Tab.news)

            RankingsView()
                .tabItem { Label("榜单", systemImage: "chart.bar.fill") }
                .tag(Tab.ranks)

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