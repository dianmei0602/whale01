import Foundation
import UserNotifications

/// 待办到期提醒：每次数据变动后整体重排，简单且不会留下孤儿通知
enum Reminders {
    private static let prefix = "todo-"

    static func sync(_ items: [TodoItem]) async {
        let center = UNUserNotificationCenter.current()
        let dueItems = items.filter { !$0.isDone && ($0.dueDate ?? .distantPast) > Date() }

        let status = await authorizationStatus(center)
        var allowed = status == .authorized || status == .provisional
        if status == .notDetermined, !dueItems.isEmpty {
            allowed = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
        guard allowed else { return }

        let pending = await pendingRequests(center)
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        if !ours.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ours)
        }

        for item in dueItems {
            guard let due = item.dueDate else { continue }
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.notes.isEmpty ? "该做这件事了" : item.notes
            content.sound = .default

            var components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
            components.second = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: prefix + item.id.uuidString,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    /// 取消某条待办的提醒（删除/完成时顺带清掉）
    static func cancel(id: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [prefix + id.uuidString])
    }

    private static func authorizationStatus(_ center: UNUserNotificationCenter) async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }

    private static func pendingRequests(_ center: UNUserNotificationCenter) async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { requests in
                continuation.resume(returning: requests)
            }
        }
    }
}