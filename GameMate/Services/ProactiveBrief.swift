import Foundation

/// 它主动发来的话：早上和晚上各一次，直接落在当前对话里。
/// 一天只发一次，靠 UserDefaults 记「今天这一档说过了没」。
@MainActor
enum ProactiveBrief {
    enum Slot: String {
        case morning
        case evening
    }

    private static let storageKey = "assistant.lastBrief"
    private static let muteKey = "assistant.briefMuteDay"

    /// 「今天别打扰」：只压今天，明天自动恢复
    static func isMutedToday(now: Date = Date()) -> Bool {
        UserDefaults.standard.string(forKey: muteKey) == dayToken(now)
    }

    static func muteToday(now: Date = Date()) {
        UserDefaults.standard.set(dayToken(now), forKey: muteKey)
    }

    static func unmute() {
        UserDefaults.standard.removeObject(forKey: muteKey)
    }

    /// 只在合理的时间段里主动说话：太晚或中午都不打扰
    static func dueSlot(
        now: Date = Date(),
        morningStart: Int = 6,
        eveningStart: Int = 20
    ) -> Slot? {
        let hour = Calendar.current.component(.hour, from: now)
        let morning = min(max(morningStart, 0), 11)
        let evening = min(max(eveningStart, 12), 23)
        if (morning..<12).contains(hour) { return .morning }
        if (evening..<24).contains(hour) { return .evening }
        return nil
    }

    static func hasDelivered(_ slot: Slot, now: Date = Date()) -> Bool {
        UserDefaults.standard.string(forKey: storageKey) == token(slot, now)
    }

    static func markDelivered(_ slot: Slot, now: Date = Date()) {
        UserDefaults.standard.set(token(slot, now), forKey: storageKey)
    }

    /// 单测用：清掉「今天已经说过」的标记
    static func resetDelivery() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    /// 没有 Key、或者模型请求失败时的兜底文案
    static func fallbackText(_ slot: Slot, todos: TodoStore, diary: DiaryStore) -> String {
        switch slot {
        case .morning:
            let dueToday = todos.todayItems.count
            let active = todos.active.count
            if dueToday > 0 { return "早。今天有 \(dueToday) 件到期，手上还有 \(active) 件。" }
            if active > 0 { return "早。手上 \(active) 件待办，先挑哪件？" }
            return "早。今天好像还没安排，想记点什么？"

        case .evening:
            let calendar = Calendar.current
            let done = todos.completed.filter { item in
                guard let at = item.completedAt else { return false }
                return calendar.isDateInToday(at)
            }.count
            let wroteDiary = diary.entries.contains { calendar.isDateInToday($0.date) }

            if wroteDiary { return "今天的日记写好了，早点休息。" }
            if done > 0 { return "今天完成 \(done) 件，要不要记一句？" }
            return "今天怎么样？记一句也算。"
        }
    }

    /// 截图和自动化流程里不要插话，否则每次出图的内容都不一样
    static var isSuppressedForAutomation: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-startTab") || arguments.contains("-askAssistant")
    }

    private static func token(_ slot: Slot, _ now: Date) -> String {
        "\(dayToken(now))-\(slot.rawValue)"
    }

    private static func dayToken(_ now: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: now)
    }
}
