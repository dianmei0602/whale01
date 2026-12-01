import Foundation

struct ProactiveMessage: Identifiable {
    enum Kind {
        case brief
        case task

        var icon: String {
            switch self {
            case .brief: return "bell.badge"
            case .task: return "clock.arrow.circlepath"
            }
        }

        var label: String {
            switch self {
            case .brief: return "简报"
            case .task: return "任务"
            }
        }
    }

    let id: String
    let title: String
    let detail: String
    let nextRun: Date
    let kind: Kind
}

@MainActor
enum ProactiveMessages {
    static func items(
        settings: SettingsStore,
        tasks: [ScheduledTask],
        now: Date = Date()
    ) -> [ProactiveMessage] {
        var result: [ProactiveMessage] = []

        if settings.morningBrief,
           let next = nextRun(hour: settings.morningMinutes / 60, minute: settings.morningMinutes % 60, weekdays: nil, after: now) {
            result.append(ProactiveMessage(
                id: "brief-morning",
                title: "早间简报",
                detail: "待办与今天的安排",
                nextRun: next,
                kind: .brief
            ))
        }

        if settings.eveningBrief,
           let next = nextRun(hour: settings.eveningMinutes / 60, minute: settings.eveningMinutes % 60, weekdays: nil, after: now) {
            result.append(ProactiveMessage(
                id: "brief-evening",
                title: "晚间回顾",
                detail: "完成情况与日记提醒",
                nextRun: next,
                kind: .brief
            ))
        }

        for task in tasks {
            guard let next = nextRun(
                hour: task.hour,
                minute: task.minute,
                weekdays: task.weekdays,
                after: now
            ) else { continue }
            result.append(ProactiveMessage(
                id: "task-\(task.id.uuidString)",
                title: shortened(task.prompt),
                detail: "自定义定时任务",
                nextRun: next,
                kind: .task
            ))
        }

        return result.sorted { $0.nextRun < $1.nextRun }
    }

    static func nextRun(
        hour: Int,
        minute: Int,
        weekdays: [Int]?,
        after now: Date,
        calendar: Calendar = .current
    ) -> Date? {
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now),
                  let slot = ScheduledTaskRules.slot(hour: hour, minute: minute, on: day, calendar: calendar) else {
                continue
            }
            if let weekdays, !weekdays.isEmpty,
               !weekdays.contains(calendar.component(.weekday, from: slot)) {
                continue
            }
            if slot > now { return slot }
        }
        return nil
    }

    static func timeText(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "今天 \(time)" }
        if calendar.isDateInTomorrow(date) { return "明天 \(time)" }

        let weekday = calendar.component(.weekday, from: date)
        let names = ["日", "一", "二", "三", "四", "五", "六"]
        return "周" + names[(weekday - 1 + 7) % 7] + " \(time)"
    }

    /// 简报和自定义任务落在同一时段时，给出提醒，避免一次收到两条
    static func overlappingBriefs(settings: SettingsStore, tasks: [ScheduledTask]) -> [String] {
        var result: [String] = []
        let morning = tasks.contains { (5...11).contains($0.hour) }
        let evening = tasks.contains { (17...23).contains($0.hour) }
        if settings.morningBrief, morning { result.append("早间") }
        if settings.eveningBrief, evening { result.append("晚间") }
        return result
    }

    private static func shortened(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 18 ? String(trimmed.prefix(18)) + "…" : trimmed
    }
}