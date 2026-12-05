import Foundation

enum NotesFilterKind: String, CaseIterable, Identifiable {
    case all = "全部"
    case activeTodos = "未完成"
    case completedTodos = "已完成"
    case diary = "日记"

    var id: String { rawValue }
}

enum NotesFilter {
    static func filterTodos(
        _ items: [TodoItem],
        kind: NotesFilterKind,
        query: String
    ) -> [TodoItem] {
        guard kind != .diary else { return [] }

        let byKind: [TodoItem]
        switch kind {
        case .all:
            byKind = items
        case .activeTodos:
            byKind = items.filter { !$0.isDone }
        case .completedTodos:
            byKind = items.filter { $0.isDone }
        case .diary:
            byKind = []
        }

        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return byKind }

        return byKind.filter { item in
            item.title.localizedCaseInsensitiveContains(needle)
                || item.notes.localizedCaseInsensitiveContains(needle)
        }
    }

    static func filterDiary(
        _ entries: [DiaryEntry],
        kind: NotesFilterKind,
        query: String
    ) -> [DiaryEntry] {
        guard kind == .all || kind == .diary else { return [] }

        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return entries }

        return entries.filter { entry in
            entry.title.localizedCaseInsensitiveContains(needle)
                || entry.text.localizedCaseInsensitiveContains(needle)
        }
    }
}
