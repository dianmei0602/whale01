import SwiftUI

@main
struct GameMateApp: App {
    @State private var settings = SettingsStore()
    @State private var todos = TodoStore()
    @State private var diary = DiaryStore()
    @State private var player = AudioPlayerService()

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