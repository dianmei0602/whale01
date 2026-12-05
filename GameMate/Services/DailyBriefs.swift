import Foundation
import UserNotifications

/// 早晚各一条主动提醒。iOS 的后台刷新不保证，所以只排「下一次」，
/// 每次 App 激活时按当下数据重排；一整天没打开，内容就会停在最后一次打开时的样子。
@MainActor
enum DailyBriefs {
    private static let morningID = "brief-morning"
    private static let eveningID = "brief-evening"

    static func sync(todos: TodoStore, diary: DiaryStore, settings: SettingsStore) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [morningID, eveningID])

        guard settings.morningBrief || settings.eveningBrief else { return }
        // 用户说了今天别打扰，通知也一起停
        guard !ProactiveBrief.isMutedToday() else { return }

        // 启动时不要弹系统授权框；等用户在提醒设置里主动开启时再请求
        let status = await authorizationStatus(center)
        guard status == .authorized || status == .provisional else { return }

        let now = Date()

        if settings.morningBrief {
            let content = UNMutableNotificationContent()
            content.title = "早上好"
            content.body = morningBody(todos: todos)
            content.sound = .default
            await schedule(center, id: morningID, content: content, at: next(settings.morningMinutes, after: now))
        }

        if settings.eveningBrief {
            let content = UNMutableNotificationContent()
            content.title = "今天过得怎么样"
            content.body = eveningBody(todos: todos, diary: diary)
            content.sound = .default
            await schedule(center, id: eveningID, content: content, at: next(settings.eveningMinutes, after: now))
        }
    }

    // MARK: - 文案

    private static func morningBody(todos: TodoStore) -> String {
        let active = todos.active
        guard !active.isEmpty else { return "新的一天，有什么想做的吗？点开来记一条。" }

        let dueToday = todos.todayItems.count
        if dueToday > 0 {
            return "今天有 \(dueToday) 件到期，手上还有 \(active.count) 件待办。"
        }
        return "手上还有 \(active.count) 件待办，今天挑一件先做掉？"
    }

    private static func eveningBody(todos: TodoStore, diary: DiaryStore) -> String {
        let calendar = Calendar.current
        let doneToday = todos.completed.filter { item in
            guard let doneAt = item.completedAt else { return false }
            return calendar.isDateInToday(doneAt)
        }.count

        let wroteDiary = diary.entries.contains { calendar.isDateInToday($0.date) }

        if wroteDiary {
            return doneToday > 0 ? "今天完成 \(doneToday) 件事，日记也写了。" : "今天的日记写好了。"
        }
        if doneToday > 0 {
            return "今天完成 \(doneToday) 件待办，要不要顺手记一句今天？"
        }
        return "今天还没写日记，记一句吧，哪怕只有一行。"
    }

    // MARK: - 排程

    private static func next(_ minutes: Int, after now: Date) -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = minutes / 60
        components.minute = minutes % 60
        components.second = 0

        guard var date = calendar.date(from: components) else {
            return now.addingTimeInterval(12 * 3600)
        }
        if date <= now {
            date = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        }
        return date
    }

    private static func schedule(
        _ center: UNUserNotificationCenter,
        id: String,
        content: UNMutableNotificationContent,
        at date: Date
    ) async {
        var components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        components.second = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        try? await center.add(request)
    }

    /// 用户主动开启早晚提醒时再请求系统授权，避免首次启动就被弹框打断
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