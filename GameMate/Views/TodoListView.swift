import SwiftUI

struct TodoListView: View {
    private enum EditorTarget: Identifiable {
        case create
        case edit(TodoItem)

        var id: String {
            switch self {
            case .create: return "create"
            case .edit(let item): return "edit-\(item.id.uuidString)"
            }
        }
    }

    @Environment(TodoStore.self) private var todos
    @State private var editor: EditorTarget?
    @State private var showCompleted = true

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    summaryCard

                    if todos.active.isEmpty && todos.completed.isEmpty {
                        EmptyStateView(
                            icon: "checklist",
                            title: "还没有待办",
                            message: "点右上角的 + 记下第一件想做的事"
                        )
                        .card()
                    }

                    ForEach(todos.active) { item in
                        row(item)
                    }

                    if !todos.completed.isEmpty {
                        Button {
                            withAnimation(.snappy) {
                                showCompleted.toggle()
                            }
                        } label: {
                            HStack {
                                Text("已完成 \(todos.completed.count)")
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(Theme.secondaryText)
                                Spacer()
                                Image(systemName: showCompleted ? "chevron.up" : "chevron.down")
                                    .font(.caption)
                                    .foregroundStyle(Theme.tertiaryText)
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, 6)
                        }
                        .buttonStyle(.plain)

                        if showCompleted {
                            ForEach(todos.completed) { item in
                                row(item)
                            }
                            Button("清除已完成") {
                                withAnimation(.snappy) {
                                    todos.clearCompleted()
                                }
                            }
                            .font(.footnote)
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("待办")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor = .create
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
            }
            .sheet(item: $editor) { target in
                switch target {
                case .create:
                    TodoEditorView(item: nil)
                case .edit(let item):
                    TodoEditorView(item: item)
                }
            }
        }
    }

    private var summaryCard: some View {
        let total = todos.active.count + todos.completed.count
        let done = todos.completed.count
        let progress = total == 0 ? 0.0 : Double(done) / Double(total)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(todos.active.count)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("件待办进行中")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if !todos.todayItems.isEmpty {
                    TagPill(text: "\(todos.todayItems.count) 件今天到期", color: Color.orange)
                }
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(0, geometry.size.width * progress))
                }
            }
            .frame(height: 6)

            Text("完成 \(done) / \(total)")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func row(_ item: TodoItem) -> some View {
        HStack(spacing: 12) {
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
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(item.isDone ? Theme.tertiaryText : .white)
                    .strikethrough(item.isDone, color: Theme.tertiaryText)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    if let due = item.dueDate {
                        Text(dueText(due, isOverdue: item.isOverdue))
                            .font(.caption2)
                            .foregroundStyle(item.isOverdue ? Color.orange : Theme.tertiaryText)
                    }
                    if !item.notes.isEmpty {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                }
            }

            Spacer(minLength: 4)

            Button {
                editor = .edit(item)
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
        .card(padding: 14)
        .contextMenu {
            Button("编辑") { editor = .edit(item) }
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