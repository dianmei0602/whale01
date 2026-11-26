import SwiftUI

@main
struct GameMateApp: App {
    @State private var settings = SettingsStore()
    @State private var todos = TodoStore()
    @State private var diary = DiaryStore()
    @State private var player = AudioPlayerService()

    init() {
        // CI 端到端测试用：只有带 -seedAPIKey 时才从环境变量读 Key
        AssistantViewModel.seedKeyFromEnvironmentIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(todos)
                .environment(diary)
                .environment(player)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}