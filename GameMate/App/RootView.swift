import SwiftUI

struct RootView: View {
    enum Tab: Hashable {
        case home
        case todos
        case news
        case ranks
        case music
    }

    @State private var selection: Tab = .home

    var body: some View {
        TabView(selection: $selection) {
            DashboardView()
                .tabItem { Label("首页", systemImage: "sparkles") }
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
    }
}