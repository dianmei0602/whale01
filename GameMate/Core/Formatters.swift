import Foundation

enum Format {
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.unitsStyle = .short
        return formatter
    }()

    private static let dayParser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEE"
        return formatter
    }()

    private static let monthDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M/d"
        return formatter
    }()

    private static let todayTitleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter
    }()

    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func relative(_ date: Date?) -> String {
        guard let date else { return "" }
        // 刚拉回来的数据会被格式化成「0秒后」，读起来别扭
        if Date().timeIntervalSince(date) < 60 { return "刚刚" }
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }

    static func hourLabel(_ iso: String) -> String {
        guard let marker = iso.firstIndex(of: "T") else { return iso }
        let time = iso[iso.index(after: marker)...]
        return String(time.prefix(5))
    }

    static func weekdayLabel(_ day: String) -> String {
        guard let date = dayParser.date(from: day) else { return day }
        return weekdayFormatter.string(from: date)
    }

    static func monthDay(_ day: String) -> String {
        guard let date = dayParser.date(from: day) else { return day }
        return monthDayFormatter.string(from: date)
    }

    static func todayTitle() -> String {
        todayTitleFormatter.string(from: Date())
    }

    static func clock(_ date: Date) -> String {
        clockFormatter.string(from: date)
    }

    static func price(_ cents: Int?, currency: String?) -> String {
        guard let cents else { return "—" }
        if cents <= 0 { return "免费" }
        let value = Double(cents) / 100.0
        let symbol = symbolFor(currency: currency)
        return "\(symbol)\(String(format: "%.2f", value))"
    }

    private static func symbolFor(currency: String?) -> String {
        switch currency {
        case "CNY": return "¥"
        case "USD": return "$"
        case "JPY": return "¥"
        case "EUR": return "€"
        case "KRW": return "₩"
        default: return ""
        }
    }
}