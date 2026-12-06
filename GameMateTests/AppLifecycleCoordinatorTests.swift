import XCTest
@testable import GameMate

@MainActor
final class AppLifecycleCoordinatorTests: XCTestCase {
    func testDueTasksStopAfterFirstFailureWithoutMarkingRun() async {
        let first = ScheduledTask(prompt: "第一条", hour: 8, minute: 0, weekdays: nil)
        let second = ScheduledTask(prompt: "第二条", hour: 9, minute: 0, weekdays: nil)
        let runner = FakeScheduledTaskRunner(results: [false])
        let taskStore = FakeScheduledTaskStore(tasks: [first, second])
        let coordinator = AppLifecycleCoordinator(taskRunner: runner, taskStore: taskStore)
        let stores = makeStores()

        await coordinator.runDueTasks(
            settings: stores.settings,
            todos: stores.todos,
            diary: stores.diary
        )

        XCTAssertEqual(runner.attemptedTaskIDs, [first.id])
        XCTAssertTrue(taskStore.markedRunIDs.isEmpty)
    }

    func testSuccessfulDueTasksAreMarkedInOrder() async {
        let first = ScheduledTask(prompt: "第一条", hour: 8, minute: 0, weekdays: nil)
        let second = ScheduledTask(prompt: "第二条", hour: 9, minute: 0, weekdays: nil)
        let runner = FakeScheduledTaskRunner(results: [true, true])
        let taskStore = FakeScheduledTaskStore(tasks: [first, second])
        let coordinator = AppLifecycleCoordinator(taskRunner: runner, taskStore: taskStore)
        let stores = makeStores()

        await coordinator.runDueTasks(
            settings: stores.settings,
            todos: stores.todos,
            diary: stores.diary
        )

        XCTAssertEqual(runner.attemptedTaskIDs, [first.id, second.id])
        XCTAssertEqual(taskStore.markedRunIDs, [first.id, second.id])
    }

    func testStartAndImmediateSceneActivationAreDebounced() async {
        var current = Date(timeIntervalSince1970: 1_700_000_000)
        var syncCount = 0
        var deliverCount = 0
        let runner = FakeScheduledTaskRunner(results: [])
        let taskStore = FakeScheduledTaskStore(tasks: [])
        let coordinator = AppLifecycleCoordinator(
            taskRunner: runner,
            taskStore: taskStore,
            now: { current },
            activationCooldown: 10,
            syncBriefs: { _, _, _ in syncCount += 1 },
            deliverBrief: { _, _, _, _ in deliverCount += 1 }
        )
        let stores = makeStores()
        let assistant = AssistantViewModel()

        await coordinator.start(
            settings: stores.settings,
            todos: stores.todos,
            diary: stores.diary,
            assistant: assistant
        )
        current = current.addingTimeInterval(3)
        await coordinator.sceneBecameActive(
            settings: stores.settings,
            todos: stores.todos,
            diary: stores.diary,
            assistant: assistant
        )

        XCTAssertEqual(syncCount, 1)
        XCTAssertEqual(deliverCount, 1)

        current = current.addingTimeInterval(12)
        await coordinator.sceneBecameActive(
            settings: stores.settings,
            todos: stores.todos,
            diary: stores.diary,
            assistant: assistant
        )

        XCTAssertEqual(syncCount, 2)
        XCTAssertEqual(deliverCount, 2)
    }

    func testDeliverScheduledTaskResultAppendsFormattedMessageToAssistant() {
        let assistant = AssistantViewModel()
        assistant.startNewConversation()
        let before = assistant.messages.count

        assistant.deliverScheduledTaskResult(
            prompt: "推送 GitHub Trending",
            text: "1. Infisical\n2. omlx"
        )

        XCTAssertEqual(assistant.messages.count, before + 1)
        let last = assistant.messages.last
        XCTAssertEqual(last?.role, .assistant)
        XCTAssertEqual(last?.text, "【定时任务】推送 GitHub Trending\n\n1. Infisical\n2. omlx")

        assistant.deliverScheduledTaskResult(prompt: "空内容", text: "   ")
        XCTAssertEqual(assistant.messages.count, before + 1)
    }

    private func makeStores() -> (
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore
    ) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("lifecycle-test-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "AppLifecycleCoordinatorTests.\(UUID().uuidString)")!
        addTeardownBlock {
            try? FileManager.default.removeItem(at: root)
        }
        return (
            SettingsStore(defaults: defaults),
            TodoStore(fileURL: root.appendingPathComponent("todos.json"), syncsReminders: false),
            DiaryStore(fileURL: root.appendingPathComponent("diary.json"))
        )
    }
}

@MainActor
private final class FakeScheduledTaskRunner: ScheduledTaskRunning {
    private(set) var isRunning = false
    private(set) var attemptedTaskIDs: [UUID] = []
    private var results: [Bool]

    init(results: [Bool]) {
        self.results = results
    }

    func run(
        _ task: ScheduledTask,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        assistant: AssistantViewModel?
    ) async -> Bool {
        attemptedTaskIDs.append(task.id)
        return results.isEmpty ? false : results.removeFirst()
    }
}

@MainActor
private final class FakeScheduledTaskStore: ScheduledTaskScheduling {
    private let tasks: [ScheduledTask]
    private(set) var markedRunIDs: [UUID] = []

    init(tasks: [ScheduledTask]) {
        self.tasks = tasks
    }

    func resyncNotifications() async {}
    func dueTasks(now: Date) -> [ScheduledTask] { tasks }

    func markRun(id: UUID, at date: Date) {
        markedRunIDs.append(id)
    }
}
