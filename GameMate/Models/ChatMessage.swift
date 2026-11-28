import Foundation

/// 消息里的一段内容。卡片和文字一样随消息落盘，重启后还在，
/// 不再靠界面去读全局的「这一轮出现过什么」。
enum ChatMessagePart: Hashable {
    case text(String)
    /// 这一轮做过什么：「定位到…· 搜索了 3 个来源」
    case trace(String)
    case cards([ChatCard])
    case places([ChatPlace])
    case sources([ChatSource])
}

extension ChatMessagePart: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, text, trace, cards, places, sources
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "text":
            self = .text(try container.decode(String.self, forKey: .text))
        case "trace":
            self = .trace(try container.decode(String.self, forKey: .trace))
        case "cards":
            self = .cards(try container.decode([ChatCard].self, forKey: .cards))
        case "places":
            self = .places(try container.decode([ChatPlace].self, forKey: .places))
        case "sources":
            self = .sources(try container.decode([ChatSource].self, forKey: .sources))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "未知的消息片段"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .trace(let trace):
            try container.encode("trace", forKey: .type)
            try container.encode(trace, forKey: .trace)
        case .cards(let cards):
            try container.encode("cards", forKey: .type)
            try container.encode(cards, forKey: .cards)
        case .places(let places):
            try container.encode("places", forKey: .type)
            try container.encode(places, forKey: .places)
        case .sources(let sources):
            try container.encode("sources", forKey: .type)
            try container.encode(sources, forKey: .sources)
        }
    }
}

/// 解不开的元素就跳过：一条坏片段不该让整段历史消失
private struct Lenient<Wrapped: Decodable>: Decodable {
    let value: Wrapped?

    init(from decoder: Decoder) throws {
        value = try? Wrapped(from: decoder)
    }
}

struct ChatMessage: Identifiable, Codable {
    enum Role: String, Codable {
        case user
        case assistant
    }

    let id: UUID
    let role: Role
    let parts: [ChatMessagePart]
    let date: Date

    /// 纯文字部分，喂模型历史、导出、分享都用它
    var text: String {
        parts.reduce(into: "") { result, part in
            if case .text(let value) = part { result += value }
        }
    }

    var places: [ChatPlace] {
        parts.reduce(into: []) { result, part in
            if case .places(let value) = part { result += value }
        }
    }

    var cards: [ChatCard] {
        parts.reduce(into: []) { result, part in
            if case .cards(let value) = part { result += value }
        }
    }

    var trace: String? {
        for part in parts {
            if case .trace(let value) = part { return value }
        }
        return nil
    }

    var sources: [ChatSource] {
        parts.reduce(into: []) { result, part in
            if case .sources(let value) = part { result += value }
        }
    }

    init(role: Role, text: String, date: Date = Date()) {
        self.id = UUID()
        self.role = role
        self.parts = [.text(text)]
        self.date = date
    }

    init(role: Role, parts: [ChatMessagePart], date: Date = Date()) {
        self.id = UUID()
        self.role = role
        self.parts = parts
        self.date = date
    }

    private enum CodingKeys: String, CodingKey {
        case id, role, parts, text, date
    }

    /// 老版本只存了 text，读到时包成一段纯文字，不丢历史
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        role = try container.decode(Role.self, forKey: .role)
        date = try container.decode(Date.self, forKey: .date)

        if let raw = try container.decodeIfPresent([Lenient<ChatMessagePart>].self, forKey: .parts) {
            self.parts = raw.compactMap(\.value)
        } else {
            let text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
            self.parts = [.text(text)]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(role, forKey: .role)
        try container.encode(parts, forKey: .parts)
        try container.encode(date, forKey: .date)
    }
}
