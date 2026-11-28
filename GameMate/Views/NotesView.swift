import SwiftUI
import Foundation

/// 记事：待办和日记按日期混排在同一条时间线上，底部一条输入栏创建两种内容。
struct NotesView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case todo
        case diary

        var id: String { rawValue }
        var title: String { self == .todo ? "待办" : "日记" }
        var placeholder: String { self == .todo ? "记一件事…" : "记一段今天…" }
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

    private enum TimelineItem: Identifiable {
        case todo(TodoItem)
        case diary(DiaryEntry)

        var id: String {
            switch self {
            case .todo(let item): return "todo-\(item.id.uuidString)"
            case .diary(let entry): return "diary-\(entry.id.uuidString)"
            }
        }

        var timestamp: Date {
            switch self {
            case .todo(let item): return item.dueDate ?? item.createdAt
            case .diary(let entry): return entry.date
            }
        }
    }

    private struct DayGroup: Identifiable {
        let id: String
        let day: Date
        let items: [TimelineItem]
    }

    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var mode: Mode = NotesView.initialMode
    @State private var editor: EditorTarget?
    @State private var draft = ""
    @State private var inputFocused = false
    @State private var inputHeight: CGFloat = 40

    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 56
    @ScaledMetric(relativeTo: .title2) private var ringLine: CGFloat = 6

    /// CI 截图仍可以用 `-startSegment diary` 直接落在日记模式
    private static var initialMode: Mode {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startSegment"),
           arguments.index(after: index) < arguments.endIndex,
           arguments[arguments.index(after: index)] == "diary" {
            return .diary
        }
        return .todo
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.m) {
                    header

                    if !todos.items.isEmpty {
                        summaryCard
                    }

                    if groups.isEmpty {
                        EmptyStateView(
                            icon: "text.book.closed",
                            title: "还没有记事",
                            message: "在下面记一件待办，或者写一段今天"
                        )
                        .card()
                    } else {
                        ForEach(groups) { group in
                            daySection(group)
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
                composer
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
                        draft = spoken
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            inputFocused = true
                        }
                    }
                }
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("记事")
                    .font(.system(.largeTitle).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)

                Text(todayLine)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: Space.s)

            Text("\(todos.active.count) 待办 · \(diary.entries.count) 日记")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var todayLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: Date())
    }

    // MARK: - 待办进度

    private var summaryCard: some View {
        let total = todos.items.count
        let done = todos.completed.count
        let remaining = todos.active.count
        let progress = total == 0 ? 0 : Double(done) / Double(total)

        return HStack(spacing: Space.m) {
            ZStack {
                Circle()
                    .stroke(Theme.stroke.opacity(0.5), lineWidth: ringLine)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: ringLine, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.snappy, value: progress)

                Text("\(Int((progress * 100).rounded()))%")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(ringLine)
            }
            .frame(width: ringSize, height: ringSize)

            VStack(alignment: .leading, spacing: 3) {
                Text(remaining == 0 ? "待办都完成了" : "还剩 \(remaining) 项待办")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Text("已完成 \(done) 项 · 今天 \(todos.todayItems.count) 项到期")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - 时间线

    private var groups: [DayGroup] {
        let calendar = Calendar.current
        var buckets: [Date: [TimelineItem]] = [:]

        for item in todos.items {
            let day = calendar.startOfDay(for: item.dueDate ?? item.createdAt)
            buckets[day, default: []].append(.todo(item))
        }
        for entry in diary.entries {
            let day = calendar.startOfDay(for: entry.date)
            buckets[day, default: []].append(.diary(entry))
        }

        return buckets.keys.sorted(by: >).map { day in
            let items = (buckets[day] ?? []).sorted { $0.timestamp < $1.timestamp }
            return DayGroup(
                id: "day-\(day.timeIntervalSince1970)",
                day: day,
                items: items
            )
        }
    }

    private func daySection(_ group: DayGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s) {
                Text(dayTitle(group.day))
                    .font(.gmMeta.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer(minLength: 0)
                Text("\(group.items.count) 条")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, Space.xs)
            .padding(.bottom, Space.xs)

            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    row(item)

                    if index < group.items.count - 1 {
                        Rectangle()
                            .fill(Theme.stroke.opacity(0.45))
                            .frame(height: 0.5)
                            .padding(.leading, 60)
                    }
                }
            }
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private func row(_ item: TimelineItem) -> some View {
        switch item {
        case .todo(let todo):
            todoRow(todo)
        case .diary(let entry):
            diaryRow(entry)
        }
    }

    private func todoRow(_ item: TodoItem) -> some View {
        HStack(alignment: .center, spacing: Space.m) {
            Button {
                if !item.isDone { TodoFeedback.completed() }
                withAnimation(.snappy) { todos.toggle(item) }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(item.isDone ? Theme.accentAlt : item.priority.color)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(item.isDone ? Theme.tertiaryText : Theme.textPrimary)
                    .strikethrough(item.isDone, color: Theme.tertiaryText)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(timeText(item))
                        .font(.gmMeta)
                        .foregroundStyle(item.isOverdue && !item.isDone ? Color.orange : Theme.secondaryText)
                        .monospacedDigit()
                    if !item.notes.isEmpty {
                        Text(item.notes)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)
                            .lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { editor = .editTodo(item) }

            Spacer(minLength: Space.s)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
                .padding(.trailing, Space.m)
        }
        .padding(.leading, 4)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .contextMenu {
            Button("编辑") { editor = .editTodo(item) }
            Button("删除", role: .destructive) {
                withAnimation(.snappy) { todos.remove(id: item.id) }
            }
        }
    }

    private func diaryRow(_ entry: DiaryEntry) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.accentAlt)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.accentAlt.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: Space.s) {
                    Text(entry.title.isEmpty ? "日记" : entry.title)
                        .font(.gmBody.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(timeText(entry.date))
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                }

                if !entry.bodyPreview.isEmpty {
                    Text(entry.bodyPreview)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .lineLimit(2)
                }
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s + 2)
        .contentShape(Rectangle())
        .onTapGesture { editor = .editDiary(entry) }
        .contextMenu {
            Button("编辑") { editor = .editDiary(entry) }
            Button("删除", role: .destructive) {
                withAnimation(.snappy) { diary.remove(id: entry.id) }
            }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        let text = formatter.string(from: day)

        if calendar.isDateInToday(day) { return "今天 · \(text)" }
        if calendar.isDateInYesterday(day) { return "昨天 · \(text)" }
        return text
    }

    private func timeText(_ item: TodoItem) -> String {
        guard let due = item.dueDate else { return "没排期" }
        let components = Calendar.current.dateComponents([.hour, .minute], from: due)
        if (components.hour ?? 0) == 0 && (components.minute ?? 0) == 0 {
            return "全天"
        }
        return timeText(due)
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - 底部输入

    private var composer: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            Button {
                withAnimation(.snappy) {
                    mode = mode == .todo ? .diary : .todo
                }
            } label: {
                Text(mode.title)
                    .font(.system(.subheadline).weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Theme.cardHigh))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("切换到\(mode == .todo ? "日记" : "待办")")

            HStack(alignment: .bottom, spacing: 2) {
                ZStack(alignment: .topLeading) {
                    if draft.isEmpty {
                        Text(mode.placeholder)
                            .font(.gmBody)
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.top, 8)
                            .allowsHitTesting(false)
                    }

                    GrowingTextView(
                        text: $draft,
                        isFocused: $inputFocused,
                        height: $inputHeight,
                        isEditable: true,
                        onSubmit: submitDraft
                    )
                    .frame(height: inputHeight)
                }
                .padding(.leading, Space.m)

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
                .accessibilityLabel("语音输入")
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.cardHigh)
            )

            InputIconButton(systemName: "plus", isEnabled: true) {
                inputFocused = false
                editor = mode == .todo ? .newTodo : .newDiary
            }
        }
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.s)
        .background(Theme.card)
    }

    private var voiceHint: String {
        mode == .todo ? "说说要做什么，说完可以先改" : "说说今天发生了什么，说完可以先改"
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submitDraft() {
        let text = trimmedDraft
        guard !text.isEmpty else { return }

        switch mode {
        case .todo:
            var item = TodoItem()
            item.title = text
            item.dueDate = NaturalDate.parse(text)
            todos.add(item)
        case .diary:
            var entry = DiaryEntry()
            entry.text = text
            diary.add(entry)
        }

        draft = ""
        inputFocused = false
    }
}
