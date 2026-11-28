import Foundation
import Observation

enum AppTab: String, Hashable {
    case home
    case assistant
    case discover
    case notes
}

/// 全局导航状态。工具可以让 App 切页，用户点页签也写这里，
/// 所以两边看到的是同一个「当前在哪」。
@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var tab: AppTab = .assistant
    /// 切到「发现」时顺带要打开的子页，比如股市
    var pendingDiscoverSource: DiscoverSource?

    private static let lastTabKey = "app.lastTab"

    private init() {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startTab"),
           arguments.index(after: index) < arguments.endIndex,
           let tab = AppTab(rawValue: arguments[arguments.index(after: index)]) {
            self.tab = tab
            return
        }
        // 没有截图参数时回到上次停留的页签，而不是每次都跳回鲸鱼
        if let raw = UserDefaults.standard.string(forKey: Self.lastTabKey),
           let saved = AppTab(rawValue: raw) {
            self.tab = saved
        }
    }

    /// 记下用户停在哪一页，下次启动直接回来
    func rememberTab() {
        UserDefaults.standard.set(tab.rawValue, forKey: Self.lastTabKey)
    }
}
