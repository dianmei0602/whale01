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
        case previewDiary(DiaryEntry)
        case voice

        var id: String {
            switch self {
            case .newTodo: return "newTodo"
            case .editTodo(let item): return "todo-\(item.id.uuidString)"
            case .newDiary: return "newDiary"
            case .editDiary(let entry): return "diary-\(entry.id.uuidString)"
            case .previewDiary(let entry): return "preview-\(entry.id.uuidString)"
            case .voice: return "voice"
            }
        }
    }

    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var router = AppRouter.shared
    @State private var mode: Mode = NotesView.initialMode
    @State private var editor: EditorTarget?
    @State private var draft = ""
    @State private var inputFocused = false
    @State private var inputHeight: CGFloat = 40
    @State private var undoItem: UndoItem?
    @State private var showSettings = false
    @State private var todosExpanded = false
    @State private var calendarMessage: String?

    private static let collapsedTodoLimit = 5

    private struct UndoItem: Identifiable {
        let id = UUID()
        let text: String
        let restore: () -> Void
    }

    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 58
    @ScaledMetric(relativeTo: .title2) private var ringLine: CGFloat = 6

    private static let modeKey = "gm.notes.mode"

    /// CI 截图仍可以用 `-startSegment diary` 直接落在日记模式
    private static var initialMode: Mode {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startSegment"),
           arguments.index(after: index) < arguments.endIndex,
           arguments[arguments.index(after: index)] == "diary" {
            return .diary
        }
        if let raw = UserDefaults.standard.string(forKey: modeKey),
           let saved = Mode(rawValue: raw) {
            return saved
        }
        return .todo
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.m) {
                    header
                        .id("tabTop")

                    if let error = todos.loadError {
                        loadErrorBanner(error) { todos.dismissLoadError() }
                    }
                    if let error = diary.loadError {
                        loadErrorBanner(error) { diary.dismissLoadError() }
                    }

                    if !todos.items.isEmpty {
                        summaryCard
                    }

                    if todos.items.isEmpty && diary.entries.isEmpty {
                        EmptyStateView(
                            icon: "text.book.closed",
                            title: "还没有足迹",
                            message: "在下面记一件待办，或者写一段今天"
                        )
                        .card()
                    } else {
                        if !todos.items.isEmpty {
                            todoSection
                        }
                        if !diary.entries.isEmpty {
                            diarySection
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
            .onChange(of: router.tabReselect) { _, _ in
                guard router.tab == .notes else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("tabTop", anchor: .top)
                }
            }
            .onChange(of: mode) { _, newMode in
                UserDefaults.standard.set(newMode.rawValue, forKey: Self.modeKey)
            }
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
            .alert(
                "系统日历",
                isPresented: Binding(
                    get: { calendarMessage != nil },
                    set: { if !$0 { calendarMessage = nil } }
                )
            ) {
                Button("好", role: .cancel) { calendarMessage = nil }
            } message: {
                Text(calendarMessage ?? "")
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
                case .previewDiary(let entry):
                    DiaryPreviewView(entry: entry)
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
    }

    // MARK: - 顶部

    private var header: some View {
        PageHeader(
            title: "足迹",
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
                    .stroke(Theme.stroke.opacity(0.45), lineWidth: ringLine)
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

            VStack(alignment: .leading, spacing: 6) {
                Text(remaining == 0 ? "待办都完成了" : "还剩 \(remaining) 项待办")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: Space.m) {
                    metric("完成", value: done, color: Theme.accent)
                    metric("待办", value: remaining, color: Theme.secondaryText)
                    metric("今日", value: todos.todayItems.count, color: .orange)
                    metric("日记", value: diary.entries.count, color: Theme.journal)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.card)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.accent.opacity(0.06))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.accent.opacity(0.20), lineWidth: 1)
        )
        .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 4)
    }

    private func metric(_ title: String, value: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(color)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(minWidth: 34, alignment: .leading)
    }

    // MARK: - 卡片

    private var sortedTodos: [TodoItem] {
        todos.items.sorted { lhs, rhs in
            if lhs.isDone != rhs.isDone { return !lhs.isDone }
            let left = lhs.dueDate ?? lhs.createdAt
            let right = rhs.dueDate ?? rhs.createdAt
            return lhs.isDone ? left > right : left < right
        }
    }

    private var sortedDiary: [DiaryEntry] {
        diary.entries.sorted { $0.date > $1.date }
    }

    private var todoSection: some View {
        let all = sortedTodos
        let canCollapse = all.count > Self.collapsedTodoLimit
        let visible = todosExpanded ? all : Array(all.prefix(Self.collapsedTodoLimit))
        let hidden = all.count - visible.count

        return labeledArea("待办", icon: "checklist", count: all.count, color: Theme.accent) {
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, todo in
                    todoRow(todo)
                    if index < visible.count - 1 { divider }
                }

                if canCollapse {
                    if !visible.isEmpty { divider }
                    collapseButton(hidden: hidden, expanded: todosExpanded)
                }
            }
        }
    }

    private var diarySection: some View {
        let all = sortedDiary
        return labeledArea("日记", icon: "book.closed.fill", count: all.count, color: Theme.journal) {
            VStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.element.id) { index, entry in
                    diaryRow(entry)
                    if index < all.count - 1 { divider }
                }
            }
        }
    }

    private func collapseButton(hidden: Int, expanded: Bool) -> some View {
        Button {
            withAnimation(.snappy) {
                todosExpanded.toggle()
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
                            .fill(color.opacity(0.15))
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(color.opacity(0.26), lineWidth: 1)
                )
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(color.opacity(0.62))
                        .frame(width: 3)
                        .padding(.vertical, 12)
                        .padding(.leading, 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 3)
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
                    if item.calendarEventID != nil {
                        Image(systemName: "calendar")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .accessibilityLabel("已写入系统日历")
                    }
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
            if item.dueDate != nil {
                Button {
                    addToCalendar(item)
                } label: {
                    Label(
                        item.calendarEventID == nil ? "加入系统日历" : "更新系统日历",
                        systemImage: "calendar.badge.plus"
                    )
                }
            }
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
                    Text(dateTimeText(entry.date, allDay: false))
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
        .onTapGesture { editor = .previewDiary(entry) }
        .contextMenu {
            Button("编辑") { editor = .editDiary(entry) }
            Button("删除", role: .destructive) {
                deleteDiary(entry)
            }
        }
    }

    private func timeText(_ item: TodoItem) -> String {
        guard let due = item.dueDate else { return "没排期" }
        let components = Calendar.current.dateComponents([.hour, .minute], from: due)
        let allDay = (components.hour ?? 0) == 0 && (components.minute ?? 0) == 0
        return dateTimeText(due, allDay: allDay)
    }

    private func dateTimeText(_ date: Date, allDay: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        let sameYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)

        if allDay {
            formatter.dateFormat = sameYear ? "M月d日" : "yyyy年M月d日"
            return formatter.string(from: date) + " 全天"
        }

        formatter.dateFormat = sameYear ? "M月d日 HH:mm" : "yyyy年M月d日 HH:mm"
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
                    Image(systemName: "waveform")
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
        .background(.ultraThinMaterial)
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

    @MainActor
    private func addToCalendar(_ item: TodoItem) {
        Task {
            do {
                let identifier = try await CalendarWriter.sync(item)
                var updated = item
                updated.calendarEventID = identifier
                todos.update(updated)
                calendarMessage = "已写入系统日历"
            } catch {
                calendarMessage = FriendlyError.text(error)
            }
        }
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

    private func loadErrorBanner(_ message: String, dismiss: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.gmMeta)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("知道了", action: dismiss)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .padding(Space.m)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
        .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 2)
    }

}
