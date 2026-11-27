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

    private struct DayGroup: Identifiable {
        let id: String
        let title: String
        let isOverdue: Bool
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
                            daySection(group)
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

        return VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("\(todos.active.count) 件进行中")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Text("本周完成 \(todos.completedThisWeek) 条")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                Spacer(minLength: Space.s)
                if !todos.todayItems.isEmpty {
                    TagPill(text: "\(todos.todayItems.count) 件今天到期", color: .orange)
                }
                Button {
                    withAnimation(.snappy) {
                        showSearch.toggle()
                        if !showSearch { query = "" }
                    }
                } label: {
                    Image(systemName: showSearch ? "xmark.circle.fill" : "magnifyingglass")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Theme.tertiaryText)
                        .frame(width: 30, height: 30)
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
            .frame(height: 4)
        }
        .padding(.horizontal, Space.xs)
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

    // MARK: - 按天分组（像日历那样）

    private var groups: [DayGroup] {
        let calendar = Calendar.current
        let now = Date()

        var overdue: [TodoItem] = []
        var byDay: [Date: [TodoItem]] = [:]
        var someday: [TodoItem] = []

        for item in todos.active where matches(item) {
            guard let due = item.dueDate else {
                someday.append(item)
                continue
            }
            if due < now {
                overdue.append(item)
                continue
            }
            byDay[calendar.startOfDay(for: due), default: []].append(item)
        }

        var result: [DayGroup] = []

        if !overdue.isEmpty {
            result.append(DayGroup(id: "overdue", title: "已逾期", isOverdue: true, items: sortedByTime(overdue)))
        }

        for day in byDay.keys.sorted() {
            if scope == .today && !calendar.isDateInToday(day) { continue }
            result.append(
                DayGroup(
                    id: "day-\(day.timeIntervalSince1970)",
                    title: dayTitle(day),
                    isOverdue: false,
                    items: sortedByTime(byDay[day] ?? [])
                )
            )
        }

        if scope == .all, !someday.isEmpty {
            result.append(DayGroup(id: "someday", title: "没排期", isOverdue: false, items: someday))
        }

        return result
    }

    private func sortedByTime(_ items: [TodoItem]) -> [TodoItem] {
        items.sorted { lhs, rhs in
            let left = lhs.dueDate ?? .distantFuture
            let right = rhs.dueDate ?? .distantFuture
            if left != right { return left < right }
            return lhs.priority.rawValue > rhs.priority.rawValue
        }
    }

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        let text = formatter.string(from: day)

        if calendar.isDateInToday(day) { return "今天 · \(text)" }
        if calendar.isDateInTomorrow(day) { return "明天 · \(text)" }
        return text
    }

    private func daySection(_ group: DayGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s) {
                Text(group.title)
                    .font(.gmMeta.weight(.semibold))
                    .foregroundStyle(group.isOverdue ? Color.orange : Theme.secondaryText)
                Spacer(minLength: 0)
                Text("\(group.items.count) 条")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, Space.xs)
            .padding(.bottom, Space.xs)

            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    SwipeRow(
                        onComplete: {
                            withAnimation(.snappy) { todos.toggle(item) }
                        },
                        onDelete: {
                            withAnimation(.snappy) { todos.remove(id: item.id) }
                        }
                    ) {
                        rowContent(item)
                            .padding(.vertical, Space.s + 2)
                    }

                    if index < group.items.count - 1 {
                        Rectangle()
                            .fill(Theme.stroke.opacity(0.45))
                            .frame(height: 0.5)
                            .padding(.leading, 62)
                    }
                }
            }
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func rowContent(_ item: TodoItem) -> some View {
        HStack(alignment: .center, spacing: Space.m) {
            Text(timeLabel(item))
                .font(.gmMeta.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(item.isOverdue ? Color.orange : Theme.secondaryText)
                .frame(width: 44, alignment: .trailing)
                .padding(.leading, Space.m)

            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(item.priority.color.opacity(item.isDone ? 0.35 : 1))
                .frame(width: 3, height: 34)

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

                if let rule = item.repeatRule {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 10))
                        Text(rule.title)
                    }
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                }
            }

            Spacer(minLength: Space.s)

            Button {
                withAnimation(.snappy) { todos.toggle(item) }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(item.isDone ? Theme.accentAlt : item.priority.color)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            Button {
                onEdit(item)
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(width: 32, height: 44)
            }
            .buttonStyle(.plain)
            .padding(.trailing, Space.xs)
        }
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

    private func timeLabel(_ item: TodoItem) -> String {
        guard let due = item.dueDate else { return "—" }
        let components = Calendar.current.dateComponents([.hour, .minute], from: due)
        if (components.hour ?? 0) == 0 && (components.minute ?? 0) == 0 {
            return "全天"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: due)
    }

    // MARK: - 已完成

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
                        .font(.gmMeta.weight(.semibold))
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
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        rowContent(item)
                            .padding(.vertical, Space.s)

                        if index < items.count - 1 {
                            Rectangle()
                                .fill(Theme.stroke.opacity(0.45))
                                .frame(height: 0.5)
                                .padding(.leading, 62)
                        }
                    }
                }
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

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

    private func matches(_ item: TodoItem) -> Bool {
        guard !query.isEmpty else { return true }
        return item.title.localizedCaseInsensitiveContains(query)
            || item.notes.localizedCaseInsensitiveContains(query)
    }
}