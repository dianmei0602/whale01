import SwiftUI
import Foundation
import UIKit

struct RootView: View {
    @State private var router = AppRouter.shared
    @State private var bridge = CommandBridge.shared

    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(AssistantViewModel.self) private var assistant
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("gm.permissionIntro.v1") private var permissionIntroDone = false
    @AppStorage("gm.permissionIntroAllowed.v1") private var permissionIntroAllowed = false
    @State private var showPermissionIntro = false

    var body: some View {
        TabView(selection: $router.tab) {
            AssistantView()
                .tabItem { Label("鲸鱼", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(AppTab.assistant)

            DashboardView()
                .tabItem { Label("今天", systemImage: "sun.max.fill") }
                .tag(AppTab.home)

            DiscoverView()
                .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.discover)

            NotesView()
                .tabItem { Label("足迹", systemImage: "note.text") }
                .tag(AppTab.notes)
        }
        .onChange(of: router.tab) { _, _ in
            router.rememberTab()
            hideKeyboard()
        }
        .toolbarBackground(Theme.card, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(Theme.accent)
        .onAppear {
            applyWindowAppearance()
            showPermissionIntroIfNeeded()
        }
        .onChange(of: settings.appearance) { _, _ in applyWindowAppearance() }
        .fullScreenCover(isPresented: $showPermissionIntro) {
            PermissionOnboardingView { allowed in
                permissionIntroDone = true
                permissionIntroAllowed = allowed
                showPermissionIntro = false
                if allowed {
                    Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: router.tab)
        .task {
            routePendingCommand()
            // 先排通知：简报要等模型，不能让它拖住通知
            await DailyBriefs.sync(
                todos: todos,
                diary: diary,
                settings: settings,
                requestAuthorization: permissionIntroAllowed
            )
            // 主动消息跟着 App 走，不再依赖用户点开对话页
            await assistant.deliverBriefIfDue(todos: todos, diary: diary, settings: settings)
        }
        .onChange(of: bridge.pending) { _, _ in
            routePendingCommand()
        }
        .onChange(of: scenePhase, initial: false) { _, phase in
            guard phase == .active else { return }
            Task {
                await DailyBriefs.sync(
                    todos: todos,
                    diary: diary,
                    settings: settings,
                    requestAuthorization: permissionIntroAllowed
                )
                await assistant.deliverBriefIfDue(todos: todos, diary: diary, settings: settings)
            }
        }
    }

    private func showPermissionIntroIfNeeded() {
        guard !permissionIntroDone else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            showPermissionIntro = true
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
