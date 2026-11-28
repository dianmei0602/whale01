import SwiftUI

/// 待办页：进度、状态筛选、便签列表。按参考稿的版式排，输入栏放在页面底部（见 NotesView）
struct TodoSectionView: View {
    @Environment(TodoStore.self) private var todos

    let onEdit: (TodoItem) -> Void
    let onCreate: () -> Void

    @State private var status: Status = .waiting

    // 跟着系统文字大小一起放大，别让数字挤出圆环或时间列
    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 88
    @ScaledMetric(relativeTo: .title2) private var ringLine: CGFloat = 9
    @ScaledMetric(relativeTo: .footnote) private var timeColumn: CGFloat = 44

    enum Status: String, CaseIterable, Identifiable {
        case waiting = "待办"
        case done = "已完成"

        var id: String { rawValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            progressCard
            statusBar

            HStack(alignment: .firstTextBaseline) {
                Text("待办便签")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(rows.count) 项")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.top, Space.xs)

            if rows.isEmpty {
                emptyCard
            } else {
                itemList
            }
        }
        .animation(.snappy, value: todos.items.count)
    }

    // MARK: - 进度

    private var progressCard: some View {
        let total = todos.items.count
        let done = todos.completed.count
        let remaining = todos.active.count
        let progress = total == 0 ? 0 : Double(done) / Double(total)

        return VStack(spacing: Space.m) {
            HStack(spacing: Space.l) {
                ZStack {
                    Circle()
                        .stroke(Theme.stroke.opacity(0.5), lineWidth: ringLine)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: ringLine, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.snappy, value: progress)

                    VStack(spacing: 0) {
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text("完成")
                            .font(.system(.caption2))
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .padding(ringLine)
                }
                .frame(width: ringSize, height: ringSize)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 12, weight: .semibold))
                        Text("任务进度")
                            .font(.gmMeta.weight(.medium))
                    }
                    .foregroundStyle(Theme.secondaryText)

                    Text(total == 0 ? "还没有任务" : (remaining == 0 ? "全部完成" : "还剩 \(remaining) 项待完成"))
                        .font(.gmTitle)
                        .foregroundStyle(Theme.textPrimary)

                    Text(total == 0 ? "在下面记一件，或用语音" : (remaining == 0 ? "所有任务都已完成" : "一件一件来，别急"))
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }

                Spacer(minLength: 0)
            }

            Rectangle()
                .fill(Theme.stroke.opacity(0.5))
                .frame(height: 0.5)

            HStack(spacing: 0) {
                stat("全部", value: total)
                divider
                stat("已完成", value: done)
                divider
                stat("待完成", value: remaining)
            }
        }
        .padding(Space.l)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func stat(_ title: String, value: Int) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke.opacity(0.5))
            .frame(width: 0.5, height: 26)
    }

    // MARK: - 状态切换

    private var statusBar: some View {
        HStack(spacing: 4) {
            ForEach(Status.allCases) { item in
                Button {
                    withAnimation(.snappy) { status = item }
                } label: {
                    Text("\(item.rawValue) \(count(of: item))")
                        .font(.gmMeta.weight(.medium))
                        .foregroundStyle(status == item ? Color.white : Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            Capsule().fill(status == item ? Theme.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.cardHigh))
    }

    private func count(of status: Status) -> Int {
        switch status {
        case .waiting: return todos.active.count
        case .done: return todos.completed.count
        }
    }

    // MARK: - 列表

    private var rows: [TodoItem] {
        switch status {
        case .waiting: return sorted(todos.active)
        case .done: return todos.completed
        }
    }

    private func sorted(_ items: [TodoItem]) -> [TodoItem] {
        items.sorted { lhs, rhs in
            let left = lhs.dueDate ?? .distantFuture
            let right = rhs.dueDate ?? .distantFuture
            if left != right { return left < right }
            return lhs.priority.rawValue > rhs.priority.rawValue
        }
    }

    private var itemList: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                SwipeRow(
                    onComplete: {
                        if !item.isDone { TodoFeedback.completed() }
                        withAnimation(.snappy) { todos.toggle(item) }
                    },
                    onDelete: {
                        withAnimation(.snappy) { todos.remove(id: item.id) }
                    }
                ) {
                    rowContent(item)
                        .padding(.vertical, Space.s + 2)
                }

                if index < rows.count - 1 {
                    Rectangle()
                        .fill(Theme.stroke.opacity(0.45))
                        .frame(height: 0.5)
                        .padding(.leading, 62)
                }
            }
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var emptyCard: some View {
        VStack(spacing: Space.m) {
            Image(systemName: status == .done ? "checkmark.circle" : "checkmark.circle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Theme.accent)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Theme.accent.opacity(0.1)))

            Text(emptyTitle)
                .font(.gmTitle)
                .foregroundStyle(Theme.textPrimary)

            Text(emptyDetail)
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if status != .done {
                Button {
                    onCreate()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                        Text("新建任务")
                            .font(.gmBody.weight(.semibold))
                    }
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.accent.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .padding(.top, Space.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
        .padding(.horizontal, Space.l)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var emptyTitle: String {
        switch status {
        case .waiting: return "还没有待办"
        case .done: return "还没有完成的任务"
        }
    }

    private var emptyDetail: String {
        switch status {
        case .waiting: return "为新任务补充标题、描述和提醒时间，或者直接在底部输入一句话"
        case .done: return "完成的任务会收在这里，方便回看"
        }
    }

    private func rowContent(_ item: TodoItem) -> some View {
        HStack(alignment: .center, spacing: Space.m) {
            Text(timeLabel(item))
                .font(.gmMeta.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(item.isOverdue ? Color.orange : Theme.secondaryText)
                .frame(width: timeColumn, alignment: .trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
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
                if !item.isDone { TodoFeedback.completed() }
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
}
