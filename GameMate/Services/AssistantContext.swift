import Foundation

/// 把「此刻用户的状态」压成几行本地事实，注入系统提示词。
/// 全部来自本地数据，不发请求、断网也成立。
@MainActor
enum AssistantContext {
    static func snapshot(todos: TodoStore, diary: DiaryStore) -> String {
        [timeLine(), todoLine(todos), diaryLine(diary)].joined(separator: "\n")
    }

    private static func timeLine() -> String {
        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 EEEE HH:mm"
        return "此刻：\(formatter.string(from: now))，\(period(now))"
    }

    private static func period(_ date: Date) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<9: return "早上"
        case 9..<12: return "上午"
        case 12..<14: return "中午"
        case 14..<18: return "下午"
        case 18..<23: return "晚上"
        default: return "深夜"
        }
    }

    private static func todoLine(_ todos: TodoStore) -> String {
        let active = todos.active
        guard !active.isEmpty else { return "待办：目前没有未完成的" }

        var parts = ["未完成 \(active.count) 件"]
        let todayCount = todos.todayItems.count
        if todayCount > 0 { parts.append("今天到期 \(todayCount) 件") }
        let overdue = active.filter { $0.isOverdue }.count
        if overdue > 0 { parts.append("其中逾期 \(overdue) 件") }

        var line = "待办：" + parts.joined(separator: "，")
        if let next = active.first(where: { $0.dueDate != nil }) {
            line += "；最近的一项是「\(next.title)」"
        }
        return line
    }

    private static func diaryLine(_ diary: DiaryStore) -> String {
        let calendar = Calendar.current
        let wroteToday = diary.entries.contains { calendar.isDateInToday($0.date) }
        guard let latest = diary.entries.max(by: { $0.date < $1.date }) else {
            return "日记：还没有写过"
        }
        if wroteToday { return "日记：今天已经写过了" }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return "日记：今天还没写；上一次是 \(formatter.string(from: latest.date))"
    }
}