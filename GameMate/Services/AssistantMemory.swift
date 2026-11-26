import Foundation

/// 助手的长期记忆：模型通过 remember 工具写入，每次请求时拼进 system prompt
enum AssistantMemory {
    private static let maxFacts = 20

    private static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("assistant_memory.json")
    }

    static func load() -> [String] {
        guard let data = try? Data(contentsOf: fileURL),
              let facts = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return facts
    }

    @discardableResult
    static func add(_ fact: String) -> Bool {
        let trimmed = fact.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        var facts = load()
        if facts.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return true
        }
        facts.append(String(trimmed.prefix(200)))
        if facts.count > maxFacts {
            facts.removeFirst(facts.count - maxFacts)
        }

        guard let data = try? JSONEncoder().encode(facts) else { return false }
        try? data.write(to: fileURL, options: .atomic)
        return true
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}