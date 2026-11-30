import Foundation
import Observation
import UserNotifications

/// App 在前台时也把闹钟/定时任务的通知弹出来并响铃
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}

/// 一次性闹钟：用本地通知在指定时间提醒。
enum AlarmScheduler {
    static func schedule(at date: Date, label: String) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let current = await settings(center)
        if current.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        let updated = await settings(center)
        guard updated.authorizationStatus == .authorized || updated.authorizationStatus == .provisional else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = "闹钟"
        content.body = label.isEmpty ? "时间到了" : label
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: "alarm-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    struct PendingAlarm {
        let id: String
        let body: String
        let date: Date?
    }

    static func pending() async -> [PendingAlarm] {
        let center = UNUserNotificationCenter.current()
        let requests = await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { continuation.resume(returning: $0) }
        }
        return requests.compactMap { request in
            guard request.identifier.hasPrefix("alarm-"),
                  let trigger = request.trigger as? UNCalendarNotificationTrigger else { return nil }
            return PendingAlarm(id: request.identifier, body: request.content.body, date: trigger.nextTriggerDate())
        }
        .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
    }

    /// 取消所有还没响的闹钟
    static func cancelAll() async -> Int {
        let alarms = await pending()
        let identifiers = alarms.map(\.id)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        return identifiers.count
    }

    private static func settings(_ center: UNUserNotificationCenter) async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { continuation.resume(returning: $0) }
        }
    }
}

/// 用户自己定的定时任务：每天或每周固定时间提醒，并在打开 App 时让助手执行。
struct ScheduledTask: Identifiable, Codable, Hashable {
    var id = UUID()
    var prompt: String
    var hour: Int
    var minute: Int
    /// 1=周日 … 7=周六；nil 表示每天
    var weekdays: [Int]?
    var createdAt = Date()
    var lastRunKey: String?
}

@MainActor
@Observable
final class ScheduledTaskStore {
    static let shared = ScheduledTaskStore()

    private(set) var tasks: [ScheduledTask] = []
    private let fileURL: URL

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("scheduled_tasks.json")
        load()
    }

    func add(prompt: String, hour: Int, minute: Int, weekdays: [Int]?) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let duplicate = tasks.contains {
            $0.prompt == trimmed && $0.hour == hour && $0.minute == minute && $0.weekdays == weekdays
        }
        guard !duplicate else { return }
        tasks.append(ScheduledTask(prompt: trimmed, hour: hour, minute: minute, weekdays: weekdays))
        save()
        Task { await syncNotifications() }
    }

    func remove(id: UUID) {
        tasks.removeAll { $0.id == id }
        save()
        Task { await syncNotifications() }
    }

    func markRun(id: UUID, at date: Date = Date()) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].lastRunKey = Self.dayKey(date)
        save()
    }

    func dueTasks(now: Date = Date()) -> [ScheduledTask] {
        let calendar = Calendar.current
        let key = Self.dayKey(now)
        let components = calendar.dateComponents([.hour, .minute, .weekday], from: now)
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        let weekday = components.weekday ?? 1

        return tasks.filter { task in
            guard task.lastRunKey != key else { return false }
            if let weekdays = task.weekdays, !weekdays.contains(weekday) { return false }
            return hour > task.hour || (hour == task.hour && minute >= task.minute)
        }
    }

    func describe(_ task: ScheduledTask) -> String {
        let time = String(format: "%02d:%02d", task.hour, task.minute)
        guard let weekdays = task.weekdays, !weekdays.isEmpty else {
            return "每天 \(time)"
        }
        let names = ["日", "一", "二", "三", "四", "五", "六"]
        let labels = weekdays.sorted().compactMap { day -> String? in
            guard day >= 1, day <= 7 else { return nil }
            return "周" + names[day - 1]
        }
        return labels.joined(separator: "、") + " " + time
    }

    private func syncNotifications() async {
        let center = UNUserNotificationCenter.current()
        let settings = await withCheckedContinuation { continuation in
            center.getNotificationSettings { continuation.resume(returning: $0) }
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        center.removePendingNotificationRequests(withIdentifiers: tasks.flatMap(Self.identifiers))

        for task in tasks {
            let content = UNMutableNotificationContent()
            content.title = "鲸鱼"
            content.body = task.prompt
            content.sound = .default

            if let weekdays = task.weekdays, !weekdays.isEmpty {
                for weekday in weekdays {
                    var components = DateComponents()
                    components.weekday = weekday
                    components.hour = task.hour
                    components.minute = task.minute
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                    let request = UNNotificationRequest(
                        identifier: "task-\(task.id.uuidString)-\(weekday)",
                        content: content,
                        trigger: trigger
                    )
                    try? await center.add(request)
                }
            } else {
                var components = DateComponents()
                components.hour = task.hour
                components.minute = task.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                let request = UNNotificationRequest(
                    identifier: "task-\(task.id.uuidString)-daily",
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }

    private static func identifiers(_ task: ScheduledTask) -> [String] {
        if let weekdays = task.weekdays, !weekdays.isEmpty {
            return weekdays.map { "task-\(task.id.uuidString)-\($0)" } + ["task-\(task.id.uuidString)-daily"]
        }
        return ["task-\(task.id.uuidString)-daily"]
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        tasks = (try? JSONDecoder().decode([ScheduledTask].self, from: data)) ?? []
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tasks) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}