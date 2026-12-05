import Foundation
import Observation

@MainActor
@Observable
final class DiaryStore {
    private(set) var entries: [DiaryEntry] = []
    /// 本地文件解析失败时给界面看
    private(set) var loadError: String?

    private let fileURL: URL

    convenience init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.init(fileURL: base.appendingPathComponent("diary.json"))
    }

    init(fileURL: URL) {
        self.fileURL = fileURL
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        load()
    }

    /// 按时间倒序，最近的日记在最上面
    var sorted: [DiaryEntry] {
        entries.sorted { $0.date > $1.date }
    }

    func add(_ entry: DiaryEntry) {
        guard let normalized = normalized(entry) else { return }
        entries.append(normalized)
        save()
    }

    func update(_ entry: DiaryEntry) {
        guard let updated = normalized(entry) else { return }
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = updated
            save()
        }
    }

    func remove(id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    /// 撤销删除：放回原来的位置
    func insert(_ entry: DiaryEntry, at index: Int) {
        let clamped = min(max(index, 0), entries.count)
        entries.insert(entry, at: clamped)
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            entries = try JSONDecoder().decode([DiaryEntry].self, from: data)
        } catch {
            AppLog.error("日记读取失败：\(error.localizedDescription)")
            loadError = "日记数据读取失败，原文件已另存备份；继续写会写入新文件。"
            preserveCorruptFile()
        }
    }

    private func preserveCorruptFile() {
        let stamp = Int(Date().timeIntervalSince1970)
        let copy = fileURL
            .deletingLastPathComponent()
            .appendingPathComponent("diary.corrupt-\(stamp).json")
        try? FileManager.default.copyItem(at: fileURL, to: copy)
    }

    func dismissLoadError() {
        loadError = nil
    }

    /// 从备份恢复；按 id 去重，返回新增条数
    @discardableResult
    func restore(_ incoming: [DiaryEntry]) -> Int {
        let existing = Set(entries.map(\.id))
        let newEntries = incoming
            .filter { !existing.contains($0.id) }
            .compactMap(normalized)
        guard !newEntries.isEmpty else { return 0 }
        entries.append(contentsOf: newEntries)
        save()
        return newEntries.count
    }

    /// 文本和图片至少有一项才算有效日记；纯图片日记保留空正文。
    private func normalized(_ entry: DiaryEntry) -> DiaryEntry? {
        var normalized = entry
        normalized.text = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.images = entry.images.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !normalized.text.isEmpty || !normalized.images.isEmpty else { return nil }
        return normalized
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            AppLog.error("日记保存失败：\(error.localizedDescription)")
        }
    }
}
