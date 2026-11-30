import Foundation

/// 聊天里的一张卡：行情、待办动作、天气。和文字一样随消息落盘。
struct StockCardRow: Codable, Hashable {
    let name: String
    let price: String
    let percent: String
    /// 涨跌值，用来决定红绿
    let change: Double
    /// 持有这只股票时才有：成本 · 盈亏
    var note: String? = nil
    /// 盈亏百分比，决定备注的红绿
    var noteChange: Double = 0
}

struct StockCard: Codable, Hashable {
    let title: String
    let rows: [StockCardRow]
    let footnote: String?
    /// 迷你走势用的收盘价序列
    var trend: [Double]? = nil
}

struct TodoCard: Codable, Hashable {
    enum State: String, Codable {
        case added
        case completed
        case rescheduled
        case deleted
    }

    let title: String
    let detail: String?
    let state: State
    /// 对应本机待办，卡片可以直接勾选完成
    var todoID: UUID? = nil
}

struct DiaryCard: Codable, Hashable {
    let title: String
    let detail: String?
    /// 对应本机日记，用来跳去足迹查看
    var entryID: UUID? = nil
}

struct WeatherCard: Codable, Hashable {
    let city: String
    let temperature: Int
    let condition: String
    let high: Int
    let low: Int
    var aqi: Int? = nil
    var aqiLevel: String? = nil
    var windDirection: String? = nil
    var windForce: Int? = nil
}

enum ChatCard: Hashable {
    case stock(StockCard)
    case todo(TodoCard)
    case diary(DiaryCard)
    case weather(WeatherCard)
}

extension ChatCard: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, stock, todo, diary, weather
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "stock":
            self = .stock(try container.decode(StockCard.self, forKey: .stock))
        case "todo":
            self = .todo(try container.decode(TodoCard.self, forKey: .todo))
        case "diary":
            self = .diary(try container.decode(DiaryCard.self, forKey: .diary))
        case "weather":
            self = .weather(try container.decode(WeatherCard.self, forKey: .weather))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "未知的卡片类型"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .stock(let card):
            try container.encode("stock", forKey: .type)
            try container.encode(card, forKey: .stock)
        case .todo(let card):
            try container.encode("todo", forKey: .type)
            try container.encode(card, forKey: .todo)
        case .diary(let card):
            try container.encode("diary", forKey: .type)
            try container.encode(card, forKey: .diary)
        case .weather(let card):
            try container.encode("weather", forKey: .type)
            try container.encode(card, forKey: .weather)
        }
    }
}

/// 这一轮里工具产出的卡片。和地点、来源一样，回合结束时快照进消息。
@MainActor
enum CardRegistry {
    /// 一轮最多挂三张，避免模型连环查询时刷屏
    private static let limit = 3
    private(set) static var items: [ChatCard] = []

    static func reset() {
        items = []
    }

    static func add(_ card: ChatCard) {
        guard items.count < limit else { return }
        items.append(card)
    }
}
