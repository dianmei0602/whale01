import Foundation
import Observation
import SwiftUI

@MainActor
protocol ScheduledTaskRunning: AnyObject {
    var isRunning: Bool { get }

    func run(
        _ task: ScheduledTask,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel?
    ) async -> Bool
}

extension ScheduledTaskRunner: ScheduledTaskRunning {
    func run(
        _ task: ScheduledTask,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel?
    ) async -> Bool {
        await run(
            task,
            settings: settings,
            todos: todos,
            diary: diary,
            assistant: assistant,
            ignoreCooldown: false
        )
    }
}

@MainActor
protocol ScheduledTaskScheduling: AnyObject {
    func resyncNotifications() async
    func dueTasks(now: Date) -> [ScheduledTask]
    func markRun(id: UUID, at date: Date)
}

extension ScheduledTaskStore: ScheduledTaskScheduling {}

@MainActor
@Observable
final class AppLifecycleCoordinator {
    private let taskRunner: any ScheduledTaskRunning
    private let taskStore: any ScheduledTaskScheduling
    private let now: () -> Date
    private let activationCooldown: TimeInterval
    private var lastActivationSyncAt: Date?
    private let syncBriefs: @MainActor (
        SettingsStore,
        TodoStore,
        DiaryStore
    ) async -> Void
    private let deliverBrief: @MainActor (
        AssistantViewModel,
        SettingsStore,
        TodoStore,
        DiaryStore
    ) async -> Void

    init(
        taskRunner: any ScheduledTaskRunning = ScheduledTaskRunner.shared,
        taskStore: any ScheduledTaskScheduling = ScheduledTaskStore.shared,
        now: @escaping () -> Date = Date.init,
        activationCooldown: TimeInterval = 10,
        syncBriefs: @escaping @MainActor (
            SettingsStore,
            TodoStore,
            DiaryStore
        ) async -> Void = { settings, todos, diary in
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
        },
        deliverBrief: @escaping @MainActor (
            AssistantViewModel,
            SettingsStore,
            TodoStore,
            DiaryStore
        ) async -> Void = { assistant, settings, todos, diary in
            await assistant.deliverBriefIfDue(todos: todos, diary: diary, settings: settings)
        }
    ) {
        self.taskRunner = taskRunner
        self.taskStore = taskStore
        self.now = now
        self.activationCooldown = activationCooldown
        self.syncBriefs = syncBriefs
        self.deliverBrief = deliverBrief
    }

    func start(
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel
    ) async {
        await performActivationSyncIfNeeded(
            settings: settings,
            todos: todos,
            diary: diary,
            assistant: assistant
        )
    }

    func sceneBecameActive(
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel
    ) async {
        await performActivationSyncIfNeeded(
            settings: settings,
            todos: todos,
            diary: diary,
            assistant: assistant
        )
    }

    private func performActivationSyncIfNeeded(
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel
    ) async {
        let current = now()
        if let lastActivationSyncAt,
           current.timeIntervalSince(lastActivationSyncAt) < activationCooldown {
            return
        }
        lastActivationSyncAt = current

        await syncBriefs(settings, todos, diary)
        await taskStore.resyncNotifications()
        await deliverBrief(assistant, settings, todos, diary)
        await runDueTasks(settings: settings, todos: todos, diary: diary, assistant: assistant)
    }

    func runActiveLoop(
        scenePhase: ScenePhase,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel? = nil
    ) async {
        guard scenePhase == .active else { return }
        while !Task.isCancelled {
            await runDueTasks(settings: settings, todos: todos, diary: diary, assistant: assistant)
            try? await Task.sleep(nanoseconds: 60_000_000_000)
        }
    }

    func runDueTasks(
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel? = nil
    ) async {
        guard !taskRunner.isRunning else { return }
        for task in taskStore.dueTasks(now: now()) {
            let finished = await taskRunner.run(
                task,
                settings: settings,
                todos: todos,
                diary: diary,
                assistant: assistant
            )
            guard finished else { break }
            taskStore.markRun(id: task.id, at: now())
        }
    }
}
