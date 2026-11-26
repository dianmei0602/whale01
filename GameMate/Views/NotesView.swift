import SwiftUI
import Foundation

struct NotesView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case todos
        case diary

        var id: String { rawValue }

        var title: String {
            switch self {
            case .todos: return "待办"
            case .diary: return "日记"
            }
        }
    }

    private enum EditorTarget: Identifiable {
        case newTodo
        case editTodo(TodoItem)
        case newDiary
        case editDiary(DiaryEntry)

        var id: String {
            switch self {
            case .newTodo: return "newTodo"
            case .editTodo(let item): return "todo-\(item.id.uuidString)"
            case .newDiary: return "newDiary"
            case .editDiary(let entry): return "diary-\(entry.id.uuidString)"
            }
        }
    }

    @State private var segment: Segment = NotesView.initialSegment
    @State private var editor: EditorTarget?

    // 允许 `-startSegment diary` 直接打开某个分段，方便截图
    private static var initialSegment: Segment {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startSegment"),
           arguments.index(after: index) < arguments.endIndex,
           let value = Segment(rawValue: arguments[arguments.index(after: index)]) {
            return value
        }
        return .todos
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    ChipBar(items: Segment.allCases, title: { $0.title }, selection: $segment)

                    switch segment {
                    case .todos:
                        TodoSectionView { item in
                            editor = .editTodo(item)
                        }
                    case .diary:
                        DiarySectionView { entry in
                            editor = .editDiary(entry)
                        }
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("记事")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor = (segment == .todos) ? .newTodo : .newDiary
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
            }
            .sheet(item: $editor) { target in
                switch target {
                case .newTodo:
                    TodoEditorView(item: nil)
                case .editTodo(let item):
                    TodoEditorView(item: item)
                case .newDiary:
                    DiaryEditorView(entry: nil)
                case .editDiary(let entry):
                    DiaryEditorView(entry: entry)
                }
            }
        }
    }
}