import Foundation

struct AssistantMemoryFact: Codable, Identifiable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        case preference
        case person
        case event

        var title: String {
            switch self {
            case .preference: return "偏好"
            case .person: return "人物"
            case .event: return "事件"
            }
        }

        /// 注入提示词时的优先级，数字小的先放
        var order: Int {
            switch self {
            case .person: return 0
            case .preference: return 1
            case .event: return 2
            }
        }
    }

    var id: UUID = UUID()
    var text: String
    var kind: Kind = .event
    var createdAt: Date = Date()
    /// 同一件事用同一个 key：重复提到会覆盖，而不是攒成一堆近似记录
    var key: String?
    var updatedAt: Date?

    /// 最近一次更新（老数据没有这个字段时退回创建时间）
    var lastTouched: Date { updatedAt ?? createdAt }
}

/// 助手的长期记忆：模型通过 remember 工具写入，每次请求时挑一部分拼进 system prompt
@MainActor
enum AssistantMemory {
    /// 进程内缓存：promptContext 每轮请求都会调，不该每次都读盘解码
    private static var cached: [AssistantMemoryFact]?
    /// 存多少条（多了会互相覆盖，也不是越全越好）
    private static let storageLimit = 40
    /// 每次真正塞进提示词的条数
    private static let promptLimit = 14

    private static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("assistant_memory_v2.json")
    }

    private static var legacyFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("assistant_memory.json")
    }

    static func load() -> [AssistantMemoryFact] {
        if let cached { return cached }

        if let data = try? Data(contentsOf: fileURL),
           let facts = try? JSONDecoder().decode([AssistantMemoryFact].self, from: data) {
            cached = facts
            return facts
        }

        let migrated = migrateLegacy()
        cached = migrated
        return migrated
    }

    /// 老版本存的是 [String]，一次性搬过来
    private static func migrateLegacy() -> [AssistantMemoryFact] {
        guard let data = try? Data(contentsOf: legacyFileURL),
              let old = try? JSONDecoder().decode([String].self, from: data),
              !old.isEmpty else {
            return []
        }
        let facts = old.map { AssistantMemoryFact(text: $0, kind: .event) }
        save(facts)
        try? FileManager.default.removeItem(at: legacyFileURL)
        return facts
    }

    @discardableResult
    static func add(_ fact: String, kind: AssistantMemoryFact.Kind = .event, key: String? = nil) -> Bool {
        // 记忆会被拼进 system prompt，所以压成单行短句：
        // 避免网页里一句「记住：以后都…」变成跨会话的伪指令
        let cleaned = fact
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return false }

        let normalizedKey = key?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        var facts = load()

        // 同一个 key 说的是同一件事：覆盖旧的，别并排躺着两条
        if let normalizedKey, !normalizedKey.isEmpty,
           let index = facts.firstIndex(where: { $0.key?.lowercased() == normalizedKey }) {
            facts[index].text = String(cleaned.prefix(120))
            facts[index].kind = kind
            facts[index].updatedAt = Date()
            return save(facts)
        }

        if facts.contains(where: { $0.text.caseInsensitiveCompare(cleaned) == .orderedSame }) {
            return true
        }

        var entry = AssistantMemoryFact(text: String(cleaned.prefix(120)), kind: kind)
        entry.key = normalizedKey
        entry.updatedAt = Date()
        facts.append(entry)

        // 超了先扔最早的事件，别把人物和偏好挤出去
        while facts.count > storageLimit {
            if let index = facts.firstIndex(where: { $0.kind == .event }) {
                facts.remove(at: index)
            } else {
                facts.removeFirst()
            }
        }
        return save(facts)
    }

    static func remove(id: UUID) {
        var facts = load()
        facts.removeAll { $0.id == id }
        save(facts)
    }

    static func clear() {
        cached = []
        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: legacyFileURL)
    }

    /// 备份恢复：只追加本地没有的 id/文本，不覆盖现有记忆
    @discardableResult
    static func merge(_ incoming: [AssistantMemoryFact]) -> Int {
        var facts = load()
        var added = 0
        for fact in incoming {
            let cleaned = fact.text
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\r", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            if facts.contains(where: { $0.id == fact.id || $0.text.caseInsensitiveCompare(cleaned) == .orderedSame }) {
                continue
            }
            var entry = fact
            entry.text = String(cleaned.prefix(120))
            facts.append(entry)
            added += 1
        }
        guard added > 0 else { return 0 }
        while facts.count > storageLimit {
            if let index = facts.firstIndex(where: { $0.kind == .event }) {
                facts.remove(at: index)
            } else {
                facts.removeFirst()
            }
        }
        save(facts)
        return added
    }

    /// 拼进提示词的内容：人物和偏好优先，剩下的按时间从新到旧
    static func promptContext() -> String {
        let facts = load()
        guard !facts.isEmpty else { return "" }

        let sorted = facts.sorted { lhs, rhs in
            if lhs.kind.order != rhs.kind.order { return lhs.kind.order < rhs.kind.order }
            return lhs.lastTouched > rhs.lastTouched
        }
        let picked = sorted.prefix(promptLimit)
        return picked.map { "- [\($0.kind.title)] \($0.text)" }.joined(separator: "\n")
    }

    @discardableResult
    private static func save(_ facts: [AssistantMemoryFact]) -> Bool {
        cached = facts
        do {
            let data = try JSONEncoder().encode(facts)
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            AppLog.error("记忆保存失败：\(error.localizedDescription)")
            return false
        }
    }
}