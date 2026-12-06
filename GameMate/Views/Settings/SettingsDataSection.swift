import SwiftUI
import UniformTypeIdentifiers

struct SettingsDataSection: View {
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var showData = false
    @State private var showDiagnostics = false
    @State private var backupURL: URL?
    @State private var exportingBackup = false
    @State private var restoringBackup = false
    @State private var importingBackup = false
    @State private var backupMessage: String?
    @State private var syncingCalendar = false
    @State private var calendarMessage: String?
    @State private var confirmClearLog = false

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $showData) {
                Button(action: exportBackup) {
                    Label(
                        exportingBackup ? "正在生成备份…" : "生成备份文件",
                        systemImage: "externaldrive"
                    )
                }
                .disabled(exportingBackup)

                if let backupURL {
                    ShareLink(item: backupURL) {
                        Label("分享备份文件", systemImage: "square.and.arrow.up")
                    }
                }

                Button(action: beginRestore) {
                    Label(
                        restoringBackup ? "正在恢复备份…" : "从备份恢复",
                        systemImage: "arrow.down.doc"
                    )
                }
                .disabled(restoringBackup)

                if let backupMessage {
                    Text(backupMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }

                Button(action: syncCalendar) {
                    Label(
                        syncingCalendar ? "正在写入日历…" : "把待办写入系统日历",
                        systemImage: "calendar.badge.plus"
                    )
                }
                .disabled(syncingCalendar)

                if let calendarMessage {
                    Text(calendarMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }

                Text("只写入有截止时间、还没完成的待办；重复待办会写成重复事件。")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)

                Text("对话会发给 DeepSeek，联网搜索会发给 Tavily；语音输入、实时语音和朗读会发给火山语音。其余数据只留在本机。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                DisclosureGroup(isExpanded: $showDiagnostics) {
                    diagnosticContent
                } label: {
                    Text("诊断日志")
                }
            } label: {
                SettingsSectionLabel(
                    title: "数据与隐私",
                    icon: "lock.shield",
                    summary: "备份 · 版本 \(SettingsActions.appVersion)"
                )
            }
        }
        .fileImporter(
            isPresented: $importingBackup,
            allowedContentTypes: [.json],
            onCompletion: restoreBackup
        )
        .alert("清空诊断日志？", isPresented: $confirmClearLog) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                AppLog.clear()
            }
        } message: {
            Text("本地诊断日志文件会被清空，无法撤销。")
        }
    }

    @ViewBuilder
    private var diagnosticContent: some View {
        if FileManager.default.fileExists(atPath: AppLog.fileURL.path) {
            ShareLink(item: AppLog.fileURL) {
                Label("导出诊断日志", systemImage: "square.and.arrow.up")
            }
            Button("清空日志", role: .destructive) {
                confirmClearLog = true
            }
        } else {
            Text("暂无日志")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func exportBackup() {
        Task {
            exportingBackup = true
            defer { exportingBackup = false }
            backupURL = await BackupBuilder.makeFile(todos: todos.items, diary: diary.entries)
            backupMessage = backupURL == nil ? "备份生成失败，稍后再试" : nil
        }
    }

    private func beginRestore() {
        backupMessage = nil
        importingBackup = true
    }

    private func restoreBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            Task {
                restoringBackup = true
                defer { restoringBackup = false }
                do {
                    let restored = try await BackupBuilder.restore(
                        from: url,
                        todos: todos,
                        diary: diary
                    )
                    backupMessage = "已恢复 \(restored.diaries) 篇日记、\(restored.todos) 条待办、\(restored.scheduledTasks) 个定时任务、\(restored.images) 张图片、\(restored.memories) 条记忆、\(restored.conversations) 段对话"
                } catch {
                    backupMessage = FriendlyError.text(error)
                }
            }
        case .failure(let error):
            backupMessage = FriendlyError.text(error)
        }
    }

    private func syncCalendar() {
        Task {
            syncingCalendar = true
            defer { syncingCalendar = false }
            calendarMessage = await SettingsActions.syncTodosToCalendar(todos: todos)
        }
    }
}
