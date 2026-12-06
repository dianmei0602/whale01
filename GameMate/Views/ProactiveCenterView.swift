import SwiftUI
import UIKit

/// 定时任务与最近执行结果的统一入口。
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
    @Environment(AssistantViewModel.self) private var assistant

    @State private var scheduled = ScheduledTaskStore.shared
    @State private var runs = ScheduledTaskRunStore.shared
    @State private var runner = ScheduledTaskRunner.shared
    @State private var editing = false
    @State private var runningTaskID: UUID?
    @State private var selectedRun: ScheduledTaskRun?
    @State private var confirmClearRuns = false

    var body: some View {
        List {
            resultSection
            taskSection
            templateSection
            editLockSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("主动消息")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { runs.markAllRead() }
        .sheet(item: $selectedRun) { run in
            ScheduledTaskRunDetailView(run: run)
        }
        .alert("清空全部最近结果？", isPresented: $confirmClearRuns) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { runs.clear() }
        } message: {
            Text("仅删除这里的执行历史，不影响已经发到「鲸鱼」对话里的内容。")
        }
    }

    private var editLockSection: some View {
        Section {
            Toggle(isOn: $editing) {
                Label(
                    editing ? "编辑模式已开启" : "删除保护已开启",
                    systemImage: editing ? "lock.open.fill" : "lock.fill"
                )
            }
            .tint(Theme.accent)
        } footer: {
            Text(editing
                 ? "现在可以删除定时任务或清空最近结果。"
                 : "查看结果、立即运行与添加模板随时可用；开启编辑可删除任务或清空历史。")
        }
    }

    private var taskSection: some View {
        Section("自定义任务") {
            if scheduled.tasks.isEmpty {
                Text("还没有定时任务。可以直接从下方「快捷模板」一键添加，或在「鲸鱼」里说「每天早上八点推荐新闻」。")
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

                        Button {
                            runNow(task)
                        } label: {
                            if runningTaskID == task.id || (runner.isRunning && runningTaskID == nil) {
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 36, height: 36)
                            } else {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Rectangle())
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(runner.isRunning)
                        .accessibilityLabel("立即运行定时任务")

                        if editing {
                            Button(role: .destructive) {
                                scheduled.remove(id: task.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.red)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("删除定时任务")
                        }
                    }
                }
            }

            Text("定时任务只做查询和总结，不会自动改待办、日记或持仓；跑完会同步发到「鲸鱼」对话里。")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private var templateSection: some View {
        Section("快捷模板") {
            ForEach(ScheduledTaskTemplate.presets) { template in
                let added = template.isAdded(in: scheduled.tasks)
                HStack(spacing: Space.s) {
                    Image(systemName: template.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.accent.opacity(0.10)))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                        Text(template.subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: Space.xs)

                    if added {
                        Text("已添加")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Theme.stroke.opacity(0.45)))
                    } else {
                        Button("添加") {
                            addTemplate(template)
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(Theme.accent)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var resultSection: some View {
        Section("最近结果") {
            if runs.runs.isEmpty {
                Text("到点会发通知，跑完后结果会出现在这里并同步发到「鲸鱼」对话里。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(runs.runs.prefix(10)) { run in
                    Button {
                        selectedRun = run
                    } label: {
                        HStack(alignment: .top, spacing: Space.s) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(run.failed ? Theme.warning : Theme.accent)
                                        .frame(width: 6, height: 6)
                                    Text(run.prompt)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(run.createdAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(Theme.tertiaryText)
                                }
                                Text(run.text)
                                    .font(.footnote)
                                    .lineLimit(4)
                                    .foregroundStyle(run.failed ? .orange : Theme.secondaryText)
                                    .multilineTextAlignment(.leading)
                            }
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryText)
                                .padding(.top, 3)
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if editing {
                    Button("清空结果", role: .destructive) {
                        confirmClearRuns = true
                    }
                    .font(.caption)
                }
            }
        }
    }

    private func addTemplate(_ template: ScheduledTaskTemplate) {
        _ = scheduled.add(
            prompt: template.prompt,
            hour: template.hour,
            minute: template.minute,
            weekdays: template.weekdays
        )
        Task {
            _ = await DailyBriefs.requestAuthorizationIfNeeded()
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
        }
    }

    private func runNow(_ task: ScheduledTask) {
        guard !runner.isRunning else { return }
        runningTaskID = task.id
        Task {
            defer { runningTaskID = nil }
            let ok = await runner.run(
                task,
                settings: settings,
                todos: todos,
                diary: diary,
                assistant: assistant,
                ignoreCooldown: true
            )
            if ok {
                runs.markAllRead()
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
}

/// 单条定时任务结果的全文详情页，支持复制、重试以及带入「鲸鱼」继续聊。
struct ScheduledTaskRunDetailView: View {
    let run: ScheduledTaskRun

    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(AssistantViewModel.self) private var assistant

    @State private var scheduled = ScheduledTaskStore.shared
    @State private var runner = ScheduledTaskRunner.shared
    @State private var copied = false
    @State private var sentToChat = false

    private var matchingTask: ScheduledTask? {
        scheduled.tasks.first { $0.id == run.taskID }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: run.failed ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(run.failed ? Theme.warning : Theme.accent)
                            Text(run.failed ? "执行失败" : "执行完成")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(run.failed ? Theme.warning : Theme.accent)
                            Spacer()
                            Text(run.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(Theme.tertiaryText)
                        }

                        Text(run.prompt)
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .padding(Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 0, tint: run.failed ? Theme.warning : Theme.accentAlt)

                    VStack(alignment: .leading, spacing: Space.s) {
                        Text(run.text)
                            .font(.body)
                            .foregroundStyle(run.failed ? Theme.warning : Theme.textPrimary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 0)

                    HStack(spacing: Space.s) {
                        Button {
                            UIPasteboard.general.string = run.text
                            copied = true
                        } label: {
                            Label(copied ? "已复制" : "复制全文", systemImage: copied ? "checkmark" : "doc.on.doc")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                        }
                        .buttonStyle(.bordered)

                        if !run.failed {
                            Button {
                                sendToAssistantAndOpen()
                            } label: {
                                Label(sentToChat ? "已进入对话" : "去鲸鱼继续聊", systemImage: "bubble.left.and.bubble.right.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                        } else if let task = matchingTask {
                            Button {
                                retryTask(task)
                            } label: {
                                if runner.isRunning {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                } else {
                                    Label("重试一次", systemImage: "arrow.clockwise")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                            .disabled(runner.isRunning)
                        }
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.m)
            }
            .background(AppBackground())
            .navigationTitle("任务结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func sendToAssistantAndOpen() {
        sentToChat = true
        assistant.deliverScheduledTaskResult(
            prompt: run.prompt,
            text: run.text,
            createdAt: run.createdAt
        )
        dismiss()
        AppNavigationModel.shared.dismissCurrentRoute()
        AppNavigationModel.shared.send(.selectTab(.assistant))
    }

    private func retryTask(_ task: ScheduledTask) {
        guard !runner.isRunning else { return }
        Task {
            let ok = await runner.run(
                task,
                settings: settings,
                todos: todos,
                diary: diary,
                assistant: assistant,
                ignoreCooldown: true
            )
            if ok {
                dismiss()
            }
        }
    }
}