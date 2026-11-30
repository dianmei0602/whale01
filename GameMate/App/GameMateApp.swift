import SwiftUI
import UserNotifications

@main
struct GameMateApp: App {
    @State private var settings = SettingsStore()
    @State private var todos = TodoStore()
    @State private var diary = DiaryStore()
    @State private var player = AudioPlayerService.shared
    @State private var stock = StockStore.shared
    /// 助手是 App 级的：对话状态不该跟着某个页面重建
    @State private var assistant = AssistantViewModel()

    init() {
        // CI 端到端测试用：只有带 -seedAPIKey 时才从环境变量读 Key
        AssistantViewModel.seedKeyFromEnvironmentIfNeeded()
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(todos)
                .environment(diary)
                .environment(player)
                .environment(stock)
                .environment(assistant)
                .tint(Theme.accent)
        }
    }
}

/// 默认跟随系统；只有截图流程会传 `-appearance light|dark` 把外观钉死
enum AppearanceOverride {
    static var forced: ColorScheme? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-appearance"),
              arguments.index(after: index) < arguments.endIndex else {
            return nil
        }
        switch arguments[arguments.index(after: index)] {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}