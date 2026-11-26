import Foundation
import Observation

@MainActor
@Observable
final class DiaryStore {
    private(set) var entries: [DiaryEntry] = []

    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("diary.json")
        load()
    }

    /// 按时间倒序，最近的日记在最上面
    var sorted: [DiaryEntry] {
        entries.sorted { $0.date > $1.date }
    }

    func add(_ entry: DiaryEntry) {
        var newEntry = entry
        let trimmed = newEntry.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        newEntry.text = trimmed
        entries.append(newEntry)
        save()
    }

    func update(_ entry: DiaryEntry) {
        let trimmed = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            remove(id: entry.id)
            return
        }
        var updated = entry
        updated.text = trimmed
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = updated
            save()
        }
    }

    func remove(id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([DiaryEntry].self, from: data) else {
            return
        }
        entries = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}