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

    var tab: AppTab = .home
    /// 助手让 App 打开股票页时，切到「今天」并弹出股票面板
    var pendingStockOpen = false
    /// 每加一次表示「现在要打开全屏通话」，由根视图统一弹出
    var callRequest = 0
    /// 点任务结果通知后，切到今天并打开主动消息中心
    var pendingProactiveOpen = false
    /// 重复点击当前 Tab 时递增，页面据此滚回顶部
    var tabReselect = 0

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

    func requestCall() {
        callRequest += 1
    }
}
