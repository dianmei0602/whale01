import SwiftUI
import Foundation
import UIKit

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var navigation = AppNavigationModel.shared
    @State private var mode: Mode = NotesView.initialMode
    @State private var editor: EditorTarget?
    @State private var draft = ""
    @State private var inputFocused = false
    @State private var inputHeight: CGFloat = 40
    @State private var undoItem: UndoItem?
    @State private var todosExpanded = false
    @State private var filterKind: NotesFilterKind = .all
    @State private var searchText = ""
    @State private var calendarMessage: String?

    private static let sameYearDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    private static let fullDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }()

    private static let sameYearDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter
    }()

    private static let fullDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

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
                        filterAndSearchControls

                        if filteredTodos.isEmpty && filteredDiary.isEmpty {
                            VStack(spacing: Space.s) {
                                EmptyStateView(
                                    icon: "magnifyingglass",
                                    title: "没有匹配的足迹",
                                    message: "换个关键词或切换筛选看看"
                                )
                                Button("重置筛选") {
                                    searchText = ""
                                    filterKind = .all
                                }
                                .font(.gmMeta.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                            }
                            .frame(maxWidth: .infinity)
                            .card()
                        } else {
                            if !filteredTodos.isEmpty {
                                todoSection
                            }
                            if !filteredDiary.isEmpty {
                                diarySection
                            }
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
            .onChange(of: navigation.reselectCount) { _, _ in
                guard navigation.selectedTab == .notes else { return }
                GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                    proxy.scrollTo("tabTop", anchor: .top)
                }
            }
            .onChange(of: mode) { _, newMode in
                UserDefaults.standard.set(newMode.rawValue, forKey: Self.modeKey)
            }
            // 撤销条跟输入条一起进底部 inset，避免盖住输入区/TabBar
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if let undoItem {
                        UndoBanner(text: undoItem.text) {
                            undoItem.restore()
                            GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                                self.undoItem = nil
                            }
                        }
                        .padding(.bottom, Space.s)
                        .transition(GMMotion.transition(reduceMotion: reduceMotion))
                    }

                    composer
                }
                .animation(
                    GMMotion.effective(GMMotion.spring, reduceMotion: reduceMotion),
                    value: undoItem?.id
                )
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
                navigation.send(.present(.settings))
            }
        }
    }

    private var todayLine: String {
        Format.todayTitle()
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
                    .gmAnimation(GMMotion.snappy, value: progress)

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
                    metric("今日", value: todos.todayItems.count, color: Theme.orange)
                    metric("日记", value: diary.entries.count, color: Theme.journal)
                }
            }

            Spacer(minLength: 0)
        }
        .glassCard(corner: 20, padding: Space.m, tint: Theme.accent)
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

    private var isFiltering: Bool {
        filterKind != .all || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var filterAndSearchControls: some View {
        VStack(spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                TextField("搜索待办或日记…", text: $searchText)
                    .font(.gmBody)
                    .foregroundStyle(Theme.textPrimary)
                    .submitLabel(.search)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清空搜索")
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, 9)
            .softInset(in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            ChipBar(
                items: NotesFilterKind.allCases,
                title: { $0.rawValue },
                selection: $filterKind
            )
        }
    }

    private var sortedTodos: [TodoItem] {
        todos.items.sorted { lhs, rhs in
            if lhs.isDone != rhs.isDone { return !lhs.isDone }
            let left = lhs.dueDate ?? lhs.createdAt
            let right = rhs.dueDate ?? rhs.createdAt
            return lhs.isDone ? left > right : left < right
        }
    }

    private var filteredTodos: [TodoItem] {
        NotesFilter.filterTodos(sortedTodos, kind: filterKind, query: searchText)
    }

    private var sortedDiary: [DiaryEntry] {
        diary.entries.sorted { $0.date > $1.date }
    }

    private var filteredDiary: [DiaryEntry] {
        NotesFilter.filterDiary(sortedDiary, kind: filterKind, query: searchText)
    }

    private var todoSection: some View {
        let all = filteredTodos
        let canCollapse = !isFiltering && all.count > Self.collapsedTodoLimit
        let visible = (todosExpanded || isFiltering) ? all : Array(all.prefix(Self.collapsedTodoLimit))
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
        let all = filteredDiary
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
            GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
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
                .glassCard(corner: 16, padding: 0, tint: color)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(color.opacity(0.62))
                        .frame(width: 3)
                        .padding(.vertical, 12)
                        .padding(.leading, 1)
                }
        }
    }

    private func todoRow(_ item: TodoItem) -> some View {
        HStack(alignment: .center, spacing: Space.m) {
            Button {
                if !item.isDone { TodoFeedback.completed() }
                GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { todos.toggle(item) }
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
                        .foregroundStyle(item.isOverdue && !item.isDone ? Theme.warning : Theme.secondaryText)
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
        let sameYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
        if allDay {
            let formatter = sameYear ? Self.sameYearDayFormatter : Self.fullDayFormatter
            return formatter.string(from: date) + " 全天"
        }
        let formatter = sameYear ? Self.sameYearDateTimeFormatter : Self.fullDateTimeFormatter
        return formatter.string(from: date)
    }

    // MARK: - 底部输入

    private var composer: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            Button {
                GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                    mode = mode == .todo ? .diary : .todo
                }
            } label: {
                Text(mode.title)
                    .font(.system(.subheadline).weight(.semibold))
                    .foregroundStyle(modeTint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(modeTint.opacity(0.14)))
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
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
                        .frame(width: 44, height: 44)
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
            .background {
                Color.clear
                    .softInset(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            if trimmedDraft.isEmpty {
                InputIconButton(systemName: "plus", isEnabled: true) {
                    inputFocused = false
                    editor = mode == .todo ? .newTodo : .newDiary
                }
            } else {
                InputIconButton(systemName: "arrow.up", filled: true) {
                    submitDraft()
                }
                .accessibilityLabel(mode == .todo ? "添加待办" : "写进日记")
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
        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { todos.remove(id: item.id) }
        showUndo("已删除待办") {
            todos.insert(item, at: index)
        }
    }

    private func deleteDiary(_ entry: DiaryEntry) {
        guard let index = diary.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { diary.remove(id: entry.id) }
        showUndo("已删除日记") {
            diary.insert(entry, at: index)
        }
    }

    private func showUndo(_ text: String, restore: @escaping () -> Void) {
        let item = UndoItem(text: text, restore: restore)
        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { undoItem = item }
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if undoItem?.id == item.id {
                GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { undoItem = nil }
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
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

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
                .foregroundStyle(Theme.warning)
            Text(message)
                .font(.gmMeta)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("知道了", action: dismiss)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .glassCard(corner: 12, padding: Space.m)
        .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 2)
    }

}
