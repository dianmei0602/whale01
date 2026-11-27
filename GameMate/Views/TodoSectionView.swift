import SwiftUI

struct TodoSectionView: View {
    @Environment(TodoStore.self) private var todos

    let onEdit: (TodoItem) -> Void

    @State private var showCompleted = false
    @State private var scope: Scope = .all
    @State private var showSearch = false
    @State private var query = ""

    enum Scope: String, CaseIterable, Identifiable {
        case today = "今天"
        case all = "全部"

        var id: String { rawValue }
    }

    private struct TodoGroup: Identifiable {
        let id: String
        let title: String
        let items: [TodoItem]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            summaryCard

            if todos.items.isEmpty {
                EmptyStateView(
                    icon: "checklist",
                    title: "还没有待办",
                    message: "点右上角的 + 或者麦克风，记下第一件想做的事"
                )
                .card()
            } else {
                SegmentedBar(items: Scope.allCases, title: { $0.rawValue }, selection: $scope)

                if showSearch {
                    searchField
                }

                if groups.isEmpty {
                    EmptyStateView(
                        icon: "checkmark.seal",
                        title: scope == .today ? "今天没有要做的" : "没有符合条件的待办",
                        message: query.isEmpty ? "去「全部」看看，或者加一条新的" : "换个关键词试试"
                    )
                    .card()
                } else {
                    VStack(alignment: .leading, spacing: Space.l) {
                        ForEach(groups) { group in
                            SectionBox(group.title, note: "\(group.items.count) 条") {
                                rowList(group.items, swipable: true)
                            }
                        }
                    }
                }

                if !todos.completed.isEmpty {
                    completedSection
                }
            }
        }
        .animation(.snappy, value: todos.items.count)
    }

    // MARK: - 摘要

    private var summaryCard: some View {
        let total = todos.items.count
        let done = todos.completed.count
        let progress = total == 0 ? 0.0 : Double(done) / Double(total)

        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("\(todos.active.count)")
                    .font(.gmDisplay)
                    .foregroundStyle(Theme.textPrimary)
                Text("件待办进行中")
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                Button {
                    withAnimation(.snappy) {
                        showSearch.toggle()
                        if !showSearch { query = "" }
                    }
                } label: {
                    Image(systemName: showSearch ? "xmark.circle.fill" : "magnifyingglass")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showSearch ? "关闭搜索" : "搜索待办")
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(uiColor: .tertiarySystemFill))
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(0, geometry.size.width * progress))
                }
            }
            .frame(height: 6)

            HStack(spacing: Space.xs) {
                Text("完成 \(done) / \(total)")
                if todos.completedThisWeek > 0 {
                    Text("· 本周完成 \(todos.completedThisWeek) 条")
                }
                Spacer(minLength: 0)
                if !todos.todayItems.isEmpty {
                    TagPill(text: "\(todos.todayItems.count) 件今天到期", color: .orange)
                }
            }
            .font(.gmMeta)
            .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var searchField: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
            TextField("搜索标题或备注", text: $query)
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

    // MARK: - 分组

    private var groups: [TodoGroup] {
        let calendar = Calendar.current
        let now = Date()
        let weekEnd = calendar.dateInterval(of: .weekOfYear, for: now)?.end

        var overdue: [TodoItem] = []
        var today: [TodoItem] = []
        var thisWeek: [TodoItem] = []
        var later: [TodoItem] = []
        var someday: [TodoItem] = []

        for item in todos.active where matches(item) {
            guard let due = item.dueDate else {
                someday.append(item)
                continue
            }
            if due < now {
                overdue.append(item)
            } else if calendar.isDateInToday(due) {
                today.append(item)
            } else if let weekEnd, due < weekEnd {
                thisWeek.append(item)
            } else {
                later.append(item)
            }
        }

        var result: [TodoGroup] = [
            TodoGroup(id: "overdue", title: "已逾期", items: overdue),
            TodoGroup(id: "today", title: "今天", items: today)
        ]

        if scope == .all {
            result.append(TodoGroup(id: "week", title: "本周", items: thisWeek))
            result.append(TodoGroup(id: "later", title: "更晚", items: later))
            result.append(TodoGroup(id: "someday", title: "没排期", items: someday))
        }

        return result.filter { !$0.items.isEmpty }
    }

    private func matches(_ item: TodoItem) -> Bool {
        guard !query.isEmpty else { return true }
        return item.title.localizedCaseInsensitiveContains(query)
            || item.notes.localizedCaseInsensitiveContains(query)
    }

    // MARK: - 列表

    private func rowList(_ items: [TodoItem], swipable: Bool) -> some View {
        GroupCard {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if swipable {
                    SwipeRow(
                        onComplete: {
                            withAnimation(.snappy) { todos.toggle(item) }
                        },
                        onDelete: {
                            withAnimation(.snappy) { todos.remove(id: item.id) }
                        }
                    ) {
                        rowContent(item)
                            .padding(.horizontal, Space.l)
                            .padding(.vertical, Space.m + 2)
                    }
                } else {
                    GroupRow(showDivider: index < items.count - 1) {
                        rowContent(item)
                    }
                }

                if swipable && index < items.count - 1 {
                    Rectangle()
                        .fill(Theme.stroke)
                        .frame(height: 1)
                        .padding(.leading, Space.l)
                }
            }
        }
    }

    private var completedSection: some View {
        let items = todos.completed

        return VStack(alignment: .leading, spacing: Space.s) {
            Button {
                withAnimation(.snappy) {
                    showCompleted.toggle()
                }
            } label: {
                HStack {
                    Text("已完成 \(items.count)")
                        .font(.gmSection)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Image(systemName: showCompleted ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.tertiaryText)
                }
                .padding(.horizontal, Space.xs)
            }
            .buttonStyle(.plain)

            if showCompleted {
                rowList(items, swipable: false)

                Button("清除已完成") {
                    withAnimation(.snappy) {
                        todos.clearCompleted()
                    }
                }
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
                .padding(.leading, Space.xs)
            }
        }
    }

    private func rowContent(_ item: TodoItem) -> some View {
        HStack(spacing: Space.m) {
            Button {
                withAnimation(.snappy) {
                    todos.toggle(item)
                }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 23))
                    .foregroundStyle(item.isDone ? Theme.accentAlt : item.priority.color)
            }
            .buttonStyle(.plain)

            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(item.priority.color.opacity(item.isDone ? 0.35 : 1))
                .frame(width: 4, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(item.isDone ? Theme.tertiaryText : Theme.textPrimary)
                    .strikethrough(item.isDone, color: Theme.tertiaryText)
                    .lineLimit(2)

                if !item.notes.isEmpty {
                    Text(item.notes)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .lineLimit(1)
                }

                HStack(spacing: Space.s) {
                    if let due = item.dueDate {
                        Text(dueText(due, isOverdue: item.isOverdue))
                            .font(.gmMeta)
                            .foregroundStyle(item.isOverdue ? Color.orange : Theme.tertiaryText)
                    }
                    if let rule = item.repeatRule {
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 10))
                            Text(rule.title)
                        }
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                    }
                }
            }

            Spacer(minLength: Space.xs)

            Button {
                onEdit(item)
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
        .frame(minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
        .contextMenu {
            Button("编辑") { onEdit(item) }
            Button("删除", role: .destructive) {
                withAnimation(.snappy) {
                    todos.remove(id: item.id)
                }
            }
        }
    }

    private func dueText(_ date: Date, isOverdue: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        let prefix = isOverdue ? "已逾期 · " : ""
        return prefix + formatter.string(from: date)
    }
}