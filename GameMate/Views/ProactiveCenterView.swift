import SwiftUI

/// 早间简报、晚间回顾和自定义定时任务的统一入口。
struct ProactiveCenterView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ProactiveCenterContent()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { dismiss() }
                            .fontWeight(.semibold)
                    }
                }
        }
    }
}

/// 不带导航容器的内容，设置页可以直接 push。
struct ProactiveCenterContent: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var scheduled = ScheduledTaskStore.shared
    @State private var runs = ScheduledTaskRunStore.shared
    @State private var editing = false

    var body: some View {
        List {
            editLockSection

            Group {
                briefSection
                overlapSection
                taskSection
                resultSection
            }
            .disabled(!editing)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("主动消息")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { runs.markAllRead() }
    }

    private var editLockSection: some View {
        Section {
            Toggle(isOn: $editing) {
                Label(
                    editing ? "编辑模式已开启" : "主动消息已锁定",
                    systemImage: editing ? "lock.open.fill" : "lock.fill"
                )
            }
            .tint(Theme.accent)
        } footer: {
            Text(editing
                 ? "可以调整简报时间、删除任务或清空结果。"
                 : "锁定状态只能查看，避免误删定时任务或清空结果。")
        }
    }

    private var briefSection: some View {
        Section("固定简报") {
            Toggle("早间简报", isOn: briefBinding(\.morningBrief))
            if settings.morningBrief {
                DatePicker("时间", selection: timeBinding(\.morningMinutes), displayedComponents: .hourAndMinute)
            }

            Toggle("晚间回顾", isOn: briefBinding(\.eveningBrief))
            if settings.eveningBrief {
                DatePicker("时间", selection: timeBinding(\.eveningMinutes), displayedComponents: .hourAndMinute)
            }
        }
    }

    @ViewBuilder
    private var overlapSection: some View {
        let overlaps = ProactiveMessages.overlappingBriefs(settings: settings, tasks: scheduled.tasks)
        if !overlaps.isEmpty {
            Section {
                Label(
                    "\(overlaps.joined(separator: "、"))简报和自定义任务时间重叠，可能一次收到两条。",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.footnote)
                .foregroundStyle(Theme.warning)

                if settings.morningBrief, overlaps.contains("早间") {
                    Button("关闭早间简报") {
                        settings.morningBrief = false
                        syncBriefs()
                    }
                }
                if settings.eveningBrief, overlaps.contains("晚间") {
                    Button("关闭晚间回顾") {
                        settings.eveningBrief = false
                        syncBriefs()
                    }
                }
            }
        }
    }

    private var taskSection: some View {
        Section("自定义任务") {
            if scheduled.tasks.isEmpty {
                Text("还没有定时任务。在「鲸鱼」或「对话」里说「每天早上八点推荐新闻」就能创建。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(scheduled.tasks) { task in
                    HStack(alignment: .top, spacing: Space.s) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(task.prompt)
                                .font(.footnote)
                            Text(subtitle(for: task))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Button(role: .destructive) {
                            scheduled.remove(id: task.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删除定时任务")
                    }
                }
            }

            Text("定时任务只做查询和总结，不会自动改待办、日记或持仓。")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private var resultSection: some View {
        Section("最近结果") {
            if runs.runs.isEmpty {
                Text("到点会发通知；打开 App 后执行，结果会出现在这里。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(runs.runs.prefix(10)) { run in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(run.prompt)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Spacer()
                            Text(run.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundStyle(Theme.tertiaryText)
                        }
                        Text(run.text)
                            .font(.footnote)
                            .lineLimit(6)
                            .foregroundStyle(run.failed ? .orange : Theme.textPrimary)
                    }
                    .padding(.vertical, 2)
                }

                Button("清空结果", role: .destructive) {
                    runs.clear()
                }
                .font(.caption)
            }
        }
    }

    private func subtitle(for task: ScheduledTask) -> String {
        let schedule = ScheduledTaskStore.shared.describe(task)
        guard let next = ProactiveMessages.nextRun(
            hour: task.hour,
            minute: task.minute,
            weekdays: task.weekdays,
            after: Date()
        ) else {
            return schedule
        }
        return "\(schedule) · 下次 \(ProactiveMessages.timeText(next))"
    }

    private func briefBinding(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Bool>) -> Binding<Bool> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { value in
                settings[keyPath: keyPath] = value
                Task {
                    if value {
                        _ = await DailyBriefs.requestAuthorizationIfNeeded()
                    }
                    await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
                }
            }
        )
    }

    private func timeBinding(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Int>) -> Binding<Date> {
        Binding(
            get: {
                let minutes = settings[keyPath: keyPath]
                return Calendar.current.date(
                    bySettingHour: minutes / 60,
                    minute: minutes % 60,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                settings[keyPath: keyPath] = (components.hour ?? 8) * 60 + (components.minute ?? 0)
                syncBriefs()
            }
        )
    }

    private func syncBriefs() {
        Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
    }
}
