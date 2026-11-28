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
    @State private var draft = ""
    @FocusState private var inputFocused: Bool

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
                    header
                    segmentTabs

                    if segment == .todos {
                        TodoSectionView(
                            onEdit: { editor = .editTodo($0) },
                            onCreate: { editor = .newTodo }
                        )
                    } else if diary.entries.isEmpty {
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
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, Space.l)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if segment == .todos { quickAddBar }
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
                case .voice:
                    VoiceInputSheet(hint: voiceHint) { spoken in
                        if segment == .todos {
                            // 识别完先放进输入框，确认或改一改再提交
                            draft = spoken
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                inputFocused = true
                            }
                        } else {
                            saveByVoice(spoken)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(segment == .todos ? "待办" : "日记")
                    .font(.system(.largeTitle).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)

                Text(todayLine)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: Space.s)

            HStack(spacing: Space.s) {
                if segment == .diary {
                    headerButton(icon: "wave.3.right.circle", iconSize: 26) { editor = .voice }

                    // 待办的加号在底部输入栏，顶栏只给日记留一个
                    Button {
                        editor = .newDiary
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(Circle().fill(Theme.accent))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("新建日记")
                }
            }
        }
    }

    private var todayLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: Date())
    }

    /// 待办 / 日记 用明确的文字页签，不再藏进标题菜单
    private var segmentTabs: some View {
        HStack(spacing: Space.l) {
            ForEach(Segment.allCases) { item in
                Button {
                    switchTo(item)
                } label: {
                    VStack(spacing: 4) {
                        Text(item.title)
                            .font(.gmBody.weight(segment == item ? .semibold : .regular))
                            .foregroundStyle(segment == item ? Theme.textPrimary : Theme.tertiaryText)
                        Capsule()
                            .fill(segment == item ? Theme.accent : Color.clear)
                            .frame(width: 18, height: 2)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.top, -6)
    }

    private func switchTo(_ next: Segment) {
        guard next != segment else { return }
        inputFocused = false
        withAnimation(.snappy) { segment = next }
    }

    private func headerButton(icon: String, iconSize: CGFloat = 20, action: @escaping () -> Void) -> some View {
        HeaderIconButton(systemName: icon, iconSize: iconSize, action: action)
    }

    // MARK: - 底部快速输入

    private var quickAddBar: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            InputIconButton(systemName: "plus", isEnabled: true) {
                inputFocused = false
                editor = .newTodo
            }

            HStack(alignment: .bottom, spacing: 2) {
                TextField("记一件事，或点麦克风", text: $draft, axis: .vertical)
                    .font(.gmBody)
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(submitDraft)
                    .padding(.leading, Space.m)
                    .padding(.vertical, Space.s + 2)

                Button {
                    inputFocused = false
                    editor = .voice
                } label: {
                    Image(systemName: "wave.3.right.circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)
                .padding(.bottom, 4)
                .accessibilityLabel("语音记待办")
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.cardHigh)
            )

            InputIconButton(systemName: "arrow.up", isEnabled: !trimmedDraft.isEmpty, filled: !trimmedDraft.isEmpty) {
                submitDraft()
            }
        }
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.s)
        .background(Theme.card)
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submitDraft() {
        let text = trimmedDraft
        guard !text.isEmpty else { return }
        var item = TodoItem()
        item.title = text
        item.dueDate = NaturalDate.parse(text)
        todos.add(item)
        draft = ""
        inputFocused = false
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
                Image(systemName: "wave.3.right.circle")
                    .font(.system(size: 18, weight: .semibold))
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
