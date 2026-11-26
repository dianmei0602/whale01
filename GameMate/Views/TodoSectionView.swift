import SwiftUI

struct TodoSectionView: View {
    @Environment(TodoStore.self) private var todos

    let onEdit: (TodoItem) -> Void

    @State private var showCompleted = true

    var body: some View {
        VStack(spacing: Space.m) {
            summaryCard

            if todos.active.isEmpty && todos.completed.isEmpty {
                EmptyStateView(
                    icon: "checklist",
                    title: "还没有待办",
                    message: "点右上角的 + 记下第一件想做的事"
                )
                .card()
            }

            if !todos.active.isEmpty {
                activeSection
            }

            if !todos.completed.isEmpty {
                completedSection
            }
        }
    }

    private var summaryCard: some View {
        let total = todos.active.count + todos.completed.count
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
                if !todos.todayItems.isEmpty {
                    TagPill(text: "\(todos.todayItems.count) 件今天到期", color: .orange)
                }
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

            Text("完成 \(done) / \(total)")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var activeSection: some View {
        let items = todos.active

        return GroupCard {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                GroupRow(showDivider: index < items.count - 1) {
                    rowContent(item)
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
                GroupCard {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        GroupRow(showDivider: index < items.count - 1) {
                            rowContent(item)
                        }
                    }
                }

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
                    .font(.system(size: 20))
                    .foregroundStyle(item.isDone ? Theme.accentAlt : item.priority.color)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.gmBody)
                    .foregroundStyle(item.isDone ? Theme.tertiaryText : Theme.textPrimary)
                    .strikethrough(item.isDone, color: Theme.tertiaryText)
                    .lineLimit(2)

                HStack(spacing: Space.xs) {
                    if let due = item.dueDate {
                        Text(dueText(due, isOverdue: item.isOverdue))
                            .font(.gmMeta)
                            .foregroundStyle(item.isOverdue ? Color.orange : Theme.tertiaryText)
                    }
                    if !item.notes.isEmpty {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 9))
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