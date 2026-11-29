import Foundation

/// 醍醐灌顶用的一篇经典：一天两段，中午和午夜各换一次
struct DailyPassage: Identifiable, Codable, Hashable {
    let title: String
    let author: String
    let text: String

    var id: String { author + title }
    var source: String { "\(author)《\(title)》" }
}

enum DailyPassages {
    static let perDay = 2

    private static let epoch = DateComponents(calendar: .current, year: 2026, month: 1, day: 1).date ?? Date()

    static let all: [DailyPassage] = load()

    /// 每天两段：0–12 点第一段，12–24 点第二段
    static func index(now: Date = Date(), calendar: Calendar = .current) -> Int {
        guard !all.isEmpty else { return 0 }
        let start = calendar.startOfDay(for: epoch)
        let days = calendar.dateComponents(
            [.day],
            from: start,
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        let slot = calendar.component(.hour, from: now) < 12 ? 0 : 1
        let raw = days * perDay + slot
        return ((raw % all.count) + all.count) % all.count
    }

    static func passage(now: Date = Date(), calendar: Calendar = .current) -> DailyPassage {
        all.isEmpty ? fallback : all[index(now: now, calendar: calendar)]
    }

    static func nextChange(now: Date = Date(), calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: now)
        let noon = calendar.date(byAdding: .hour, value: 12, to: start) ?? now
        if now < noon { return noon }
        return calendar.date(byAdding: .day, value: 1, to: start) ?? now
    }

    private static let fallback = DailyPassage(
        title: "道德经",
        author: "老子",
        text: "千里之行，始于足下。"
    )

    private static func load() -> [DailyPassage] {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: "passages", withExtension: "json")
                ?? Bundle.main.url(forResource: "passages", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([DailyPassage].self, from: data),
              !list.isEmpty else {
            return [fallback]
        }
        return list
    }

    private final class BundleToken {}
}
