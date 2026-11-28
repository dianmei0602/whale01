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
                Menu {
                    Button("待办") { switchTo(.todos) }
                    Button("日记") { switchTo(.diary) }
                } label: {
                    HStack(spacing: 6) {
                        Text(segment == .todos ? "待办" : "日记")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                }
                .buttonStyle(.plain)

                Text(todayLine)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: Space.s)

            HStack(spacing: Space.s) {
                if segment == .diary {
                    headerButton(icon: "wave.3.right.circle", iconSize: 26) { editor = .voice }
                }

                Button {
                    editor = (segment == .todos) ? .newTodo : .newDiary
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(segment == .todos ? "新建任务" : "新建日记")
            }
        }
    }

    private var todayLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: Date())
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
        VStack(spacing: 6) {
            HStack(spacing: Space.s) {
                Button {
                    editor = .voice
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("语音记待办")

                TextField("记一件事，或点击麦克风", text: $draft)
                    .font(.gmBody)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(submitDraft)

                Button(action: submitDraft) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(trimmedDraft.isEmpty ? Theme.tertiaryText.opacity(0.45) : Theme.accent)
                        )
                }
                .buttonStyle(.plain)
                .disabled(trimmedDraft.isEmpty)
                .accessibilityLabel("提交")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(Theme.stroke.opacity(0.6), lineWidth: 1)
                    )
            )

            Text("点击提交后保存；语音识别后可先检查内容")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiaryText)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.s)
        .padding(.bottom, 6)
        .background(Theme.bg)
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