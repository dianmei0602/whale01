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
        case voice

        var id: String {
            switch self {
            case .newTodo: return "newTodo"
            case .editTodo(let item): return "todo-\(item.id.uuidString)"
            case .newDiary: return "newDiary"
            case .editDiary(let entry): return "diary-\(entry.id.uuidString)"
            case .voice: return "voice"
            }
        }
    }

    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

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

    private var isCurrentSegmentEmpty: Bool {
        switch segment {
        case .todos: return todos.active.isEmpty && todos.completed.isEmpty
        case .diary: return diary.entries.isEmpty
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    header
                    ChipBar(items: Segment.allCases, title: { $0.title }, selection: $segment)

                    switch segment {
                    case .todos:
                        if isCurrentSegmentEmpty {
                            voicePrompt(
                                headline: "还没有待办",
                                detail: "点右上角的麦克风，直接说「晚上八点打副本」，说完就是一条待办"
                            )
                        } else {
                            TodoSectionView { item in
                                editor = .editTodo(item)
                            }
                        }
                    case .diary:
                        if isCurrentSegmentEmpty {
                            voicePrompt(
                                headline: "今天还没写",
                                detail: "点右上角的麦克风，说一段话，自动记成今天的日记"
                            )
                        } else {
                            DiarySectionView { entry in
                                editor = .editDiary(entry)
                            }
                        }
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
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
                case .voice:
                    VoiceInputSheet(hint: voiceHint) { spoken in
                        saveByVoice(spoken)
                    }
                }
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text("记事")
                    .font(.gmDisplay)
                    .foregroundStyle(Theme.textPrimary)
                Text(segment == .todos ? "说一句，就多一条待办" : "说一段，记成今天的日记")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer(minLength: Space.s)
            headerButton(icon: "mic.fill") { editor = .voice }
            headerButton(icon: "plus") { editor = (segment == .todos) ? .newTodo : .newDiary }
        }
        .padding(.top, Space.xs)
    }

    private func headerButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.cardHigh))
        }
        .buttonStyle(.plain)
    }

    private var voiceHint: String {
        segment == .todos ? "说说要做什么，说完就生成一条待办" : "说说今天发生了什么，说完就记成日记"
    }

    private func saveByVoice(_ spoken: String) {
        switch segment {
        case .todos:
            var item = TodoItem()
            item.title = spoken
            todos.add(item)
        case .diary:
            var entry = DiaryEntry()
            entry.text = spoken
            diary.add(entry)
        }
    }

    private func voicePrompt(headline: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accentAlt)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.accentAlt.opacity(0.15)))
                Text(headline)
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
            }
            Text(detail)
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}