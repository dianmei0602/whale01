import Foundation
import UserNotifications

/// 保留旧版固定简报通知的清理入口与系统通知授权辅助；
/// 早间简报与晚间回顾已合并到自定义定时任务体系。
@MainActor
enum DailyBriefs {
    private static let morningID = "brief-morning"
    private static let eveningID = "brief-evening"

    static func sync(todos: TodoStore, diary: DiaryStore, settings: SettingsStore) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [morningID, eveningID])
    }

    /// 用户主动添加定时任务或开启提醒时请求系统通知授权，避免首次启动被打断
    static func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await authorizationStatus(center) {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    private static func authorizationStatus(_ center: UNUserNotificationCenter) async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }
}