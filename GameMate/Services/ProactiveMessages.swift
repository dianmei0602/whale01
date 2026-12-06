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

/// 预设的常用定时任务模板，一键添加后与自定义定时任务走同一套执行与展示闭环。
struct ScheduledTaskTemplate: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let prompt: String
    let hour: Int
    let minute: Int
    let weekdays: [Int]?

    func isAdded(in tasks: [ScheduledTask]) -> Bool {
        tasks.contains { $0.prompt == prompt }
    }

    static let presets: [ScheduledTaskTemplate] = [
        ScheduledTaskTemplate(
            id: "morning-brief",
            title: "早间简报",
            subtitle: "每天 08:30 · 天气、待办与早间热点",
            icon: "sunrise.fill",
            prompt: "生成今天的早间简报：结合当前天气、今天待办安排和重点新闻热点，简明扼要给出今日行动建议",
            hour: 8,
            minute: 30,
            weekdays: nil
        ),
        ScheduledTaskTemplate(
            id: "evening-review",
            title: "晚间回顾",
            subtitle: "每天 21:30 · 待办复盘与日记回顾",
            icon: "moon.stars.fill",
            prompt: "做一份今晚的晚间回顾：总结今天完成的待办与未完成事项，回顾近期日记状态，并给出明天优先做的 1-2 件事",
            hour: 21,
            minute: 30,
            weekdays: nil
        ),
        ScheduledTaskTemplate(
            id: "github-trending",
            title: "GitHub 热门开源",
            subtitle: "每天 09:00 · 每日热门开源速览",
            icon: "sparkles",
            prompt: "推送今天 GitHub Trending 上比较火的开源项目，挑 5-8 个，说清项目名、语言、星数和一句话简介",
            hour: 9,
            minute: 0,
            weekdays: nil
        )
    ]
}

@MainActor
enum ProactiveMessages {
    static func items(
        settings: SettingsStore,
        tasks: [ScheduledTask],
        now: Date = Date()
    ) -> [ProactiveMessage] {
        var result: [ProactiveMessage] = []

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
                detail: "定时任务",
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