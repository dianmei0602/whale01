import SwiftUI

@main
struct GameMateApp: App {
    @State private var settings = SettingsStore()
    @State private var todos = TodoStore()
    @State private var player = AudioPlayerService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(todos)
                .environment(player)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}