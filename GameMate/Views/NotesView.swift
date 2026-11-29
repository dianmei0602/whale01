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

    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var mode: Mode = NotesView.initialMode
    @State private var editor: EditorTarget?
    @State private var draft = ""
    @State private var inputFocused = false
    @State private var inputHeight: CGFloat = 40
    @State private var query = ""
    @State private var undoItem: UndoItem?
    @State private var showSettings = false
    @State private var expandedTodoDays: Set<String> = []

    private static let collapsedTodoLimit = 4

    private struct UndoItem: Identifiable {
        let id = UUID()
        let text: String
        let restore: () -> Void
    }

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
                    searchField

                    if !todos.items.isEmpty {
                        summaryCard
                    }

                    if filteredGroups.isEmpty {
                        EmptyStateView(
                            icon: trimmedQuery.isEmpty ? "text.book.closed" : "magnifyingglass",
                            title: trimmedQuery.isEmpty ? "还没有记事" : "没有找到",
                            message: trimmedQuery.isEmpty
                                ? "在下面记一件待办，或者写一段今天"
                                : "换个关键词试试"
                        )
                        .card()
                    } else {
                        ForEach(filteredGroups) { group in
                            daySection(group)
                        }
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, Space.l)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                composer
            }
            .overlay(alignment: .bottom) {
                if let undoItem {
                    UndoBanner(text: undoItem.text) {
                        undoItem.restore()
                        withAnimation(.snappy) { self.undoItem = nil }
                    }
                    .padding(.bottom, 78)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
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
        PageHeader(
            title: "记事",
            subtitle: todayLine,
            detail: "\(todos.active.count) 待办 · \(diary.entries.count) 日记"
        ) {
            HeaderIconButton(systemName: "gearshape.fill") {
                showSettings = true
            }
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

    // MARK: - 搜索

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchField: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
            TextField("搜索待办和日记", text: $query)
                .font(.gmBody)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardHigh)
        )
    }

    // MARK: - 时间线

    private var filteredGroups: [TimelineDay] {
        guard !trimmedQuery.isEmpty else { return groups }
        return groups.compactMap { group in
            let items = group.items.filter(matches)
            guard !items.isEmpty else { return nil }
            return TimelineDay(id: group.id, day: group.day, items: items)
        }
    }

    private func matches(_ item: TimelineItem) -> Bool {
        let q = trimmedQuery
        guard !q.isEmpty else { return true }
        switch item {
        case .todo(let todo):
            return todo.title.localizedCaseInsensitiveContains(q)
                || todo.notes.localizedCaseInsensitiveContains(q)
        case .diary(let entry):
            return entry.text.localizedCaseInsensitiveContains(q)
        }
    }

    private var groups: [TimelineDay] {
        TimelineBuilder.days(todos: todos.items, diary: diary.entries)
    }

    private func daySection(_ group: TimelineDay) -> some View {
        let todos = group.items.compactMap { item -> TodoItem? in
            if case .todo(let todo) = item { return todo }
            return nil
        }
        let entries = group.items.compactMap { item -> DiaryEntry? in
            if case .diary(let entry) = item { return entry }
            return nil
        }

        let canCollapse = trimmedQuery.isEmpty && todos.count > Self.collapsedTodoLimit
        let isCollapsed = canCollapse && !expandedTodoDays.contains(group.id)
        let visibleTodos = isCollapsed ? Array(todos.prefix(Self.collapsedTodoLimit)) : todos
        let hiddenCount = todos.count - visibleTodos.count

        return VStack(alignment: .leading, spacing: Space.s) {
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

            if !todos.isEmpty {
                labeledArea("待办", icon: "checklist", count: todos.count, color: Theme.accent) {
                    VStack(spacing: 0) {
                        ForEach(Array(visibleTodos.enumerated()), id: \.element.id) { index, todo in
                            todoRow(todo)
                            if index < visibleTodos.count - 1 { divider }
                        }

                        if canCollapse {
                            if !visibleTodos.isEmpty { divider }
                            collapseButton(groupID: group.id, hidden: hiddenCount, expanded: !isCollapsed)
                        }
                    }
                }
            }

            if !entries.isEmpty {
                labeledArea("日记", icon: "book.closed.fill", count: entries.count, color: Theme.journal) {
                    VStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            diaryRow(entry)
                            if index < entries.count - 1 { divider }
                        }
                    }
                }
            }
        }
    }

    private func collapseButton(groupID: String, hidden: Int, expanded: Bool) -> some View {
        Button {
            withAnimation(.snappy) {
                if expanded {
                    expandedTodoDays.remove(groupID)
                } else {
                    expandedTodoDays.insert(groupID)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                Text(expanded ? "收起待办" : "还有 \(hidden) 项待办")
                    .font(.gmMeta.weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, Space.m)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke.opacity(0.45))
            .frame(height: 0.5)
            .padding(.leading, 60)
    }

    private func labeledArea<Content: View>(
        _ title: String,
        icon: String,
        count: Int,
        color: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.gmSection.weight(.semibold))
                Text("\(count)")
                    .font(.gmMeta.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(color.opacity(0.18)))
                Spacer(minLength: 0)
            }
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(color.opacity(0.13)))

            content()
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Theme.card)
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(color.opacity(0.10))
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(color.opacity(0.22), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                deleteTodo(item)
            }
        }
    }

    private func diaryRow(_ entry: DiaryEntry) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.journal)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.journal.opacity(0.12)))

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
                deleteDiary(entry)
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
                    .foregroundStyle(modeTint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(modeTint.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("切换到\(mode == .todo ? "日记" : "待办")")

            HStack(alignment: .bottom, spacing: 2) {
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
                .padding(.leading, 4)
                .padding(.bottom, 4)
                .accessibilityLabel("语音输入")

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
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .background(Theme.card)
    }

    private var voiceHint: String {
        mode == .todo ? "说说要做什么，说完可以先改" : "说说今天发生了什么，说完可以先改"
    }

    private var modeTint: Color {
        mode == .todo ? Theme.accent : Theme.journal
    }

    private func deleteTodo(_ item: TodoItem) {
        guard let index = todos.items.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(.snappy) { todos.remove(id: item.id) }
        showUndo("已删除待办") {
            todos.insert(item, at: index)
        }
    }

    private func deleteDiary(_ entry: DiaryEntry) {
        guard let index = diary.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        withAnimation(.snappy) { diary.remove(id: entry.id) }
        showUndo("已删除日记") {
            diary.insert(entry, at: index)
        }
    }

    private func showUndo(_ text: String, restore: @escaping () -> Void) {
        let item = UndoItem(text: text, restore: restore)
        withAnimation(.snappy) { undoItem = item }
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if undoItem?.id == item.id {
                withAnimation(.snappy) { undoItem = nil }
            }
        }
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
