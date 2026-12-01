import SwiftUI
import Foundation
import UIKit

struct RootView: View {
    @State private var router = AppRouter.shared
    @State private var bridge = CommandBridge.shared
    @State private var taskRunner = ScheduledTaskRunner.shared
    @State private var taskRuns = ScheduledTaskRunStore.shared
    @State private var showCall = false
    @State private var callOrigin: AppTab = .home

    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(AssistantViewModel.self) private var assistant
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.tab) {
            DashboardView()
                .tabItem { Label("今天", systemImage: "sun.max.fill") }
                .tag(AppTab.home)
                .badge(taskRuns.unreadCount)

            AssistantView()
                .tabItem { Label("鲸鱼", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(AppTab.assistant)

            DiscoverView()
                .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.discover)

            NotesView()
                .tabItem { Label("足迹", systemImage: "note.text") }
                .tag(AppTab.notes)
        }
        .background {
            TabBarReselectObserver { index in
                let tabs: [AppTab] = [.home, .assistant, .discover, .notes]
                guard tabs.indices.contains(index) else { return }
                if tabs[index] == router.tab {
                    router.tabReselect += 1
                }
            }
            .frame(width: 0, height: 0)
        }
        .onChange(of: router.tab) { _, _ in
            router.rememberTab()
            hideKeyboard()
        }
        .onChange(of: router.callRequest) { _, _ in
            guard !showCall else { return }
            callOrigin = router.tab
            showCall = true
        }
        .fullScreenCover(isPresented: $showCall, onDismiss: {
            router.tab = callOrigin
        }) {
            VoiceCallView()
                .interactiveDismissDisabled()
        }
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(Theme.accent)
        .onAppear { applyWindowAppearance() }
        .onChange(of: settings.appearance) { _, _ in applyWindowAppearance() }
        .sensoryFeedback(.selection, trigger: router.tab)
        .task {
            routePendingCommand()
            // 先排通知：简报要等模型，不能让它拖住通知
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
            // 主动消息跟着 App 走，不再依赖用户点开对话页
            await assistant.deliverBriefIfDue(todos: todos, diary: diary, settings: settings)
            await runScheduledTasks()
        }
        .task(id: scenePhase) {
            // App 开着跨过执行时间点时也要跑，不必等下次回到前台
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await runScheduledTasks()
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            }
        }
        .onChange(of: bridge.pending) { _, _ in
            routePendingCommand()
        }
        .onChange(of: scenePhase, initial: false) { _, phase in
            guard phase == .active else { return }
            Task {
                await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
                await assistant.deliverBriefIfDue(todos: todos, diary: diary, settings: settings)
                await runScheduledTasks()
            }
        }
    }

    /// 到点的定时任务：让助手按用户定下的指令跑一轮，结果留在对话页
    @MainActor
    private func runScheduledTasks() async {
        guard !taskRunner.isRunning else { return }
        for task in ScheduledTaskStore.shared.dueTasks() {
            let finished = await taskRunner.run(
                task,
                settings: settings,
                todos: todos,
                diary: diary
            )
            guard finished else { break }
            ScheduledTaskStore.shared.markRun(id: task.id)
        }
    }

    /// 外观只在一个地方落到窗口上，避免 root 的 preferredColorScheme 和 sheet 各自重建
    private func applyWindowAppearance() {
        let mode = AppearanceOverride.forced ?? settings.appearance.colorScheme
        let style: UIUserInterfaceStyle
        switch mode {
        case .light?: style = .light
        case .dark?: style = .dark
        default: style = .unspecified
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    /// 快捷指令递进来的命令：待办在这里直接写，问题切到对话页交给 AssistantView
    private func routePendingCommand() {
        guard let command = bridge.pending else { return }

        switch command {
        case .ask, .focusInput, .startCall:
            router.tab = .assistant

        case .addDiary(let text):
            bridge.pending = nil
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            var entry = DiaryEntry()
            entry.text = trimmed
            diary.add(entry)

        case .addTodo(let title, let due):
            bridge.pending = nil

            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }

            var item = TodoItem()
            item.title = trimmed
            if let due, !due.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let date = NaturalDate.parse(due) {
                    item.dueDate = date
                } else {
                    // 解析不出也别丢：把原话记进备注，用户之后还能手动改
                    item.notes = "时间：\(due)"
                }
            }
            todos.add(item)
            router.tab = .notes
        }
    }
}
