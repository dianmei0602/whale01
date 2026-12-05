import Foundation

@MainActor
final class AppCommandRouter {
    func route(
        _ command: PendingCommand,
        navigation: AppNavigationModel,
        diary: DiaryStore,
        todos: TodoStore
    ) -> PendingCommand? {
        switch command {
        case .ask, .focusInput:
            navigation.send(.selectTab(.assistant))
            return command

        case .startCall:
            navigation.send(.selectTab(.assistant))
            navigation.requestCall(from: .assistant)
            return nil

        case .addDiary(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            var entry = DiaryEntry()
            entry.text = trimmed
            diary.add(entry)
            return nil

        case .addTodo(let title, let due):
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }

            var item = TodoItem()
            item.title = trimmed
            if let due, !due.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let date = NaturalDate.parse(due) {
                    item.dueDate = date
                } else {
                    item.notes = "时间：\(due)"
                }
            }
            todos.add(item)
            navigation.send(.selectTab(.notes))
            return nil
        }
    }
}
