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
        diary: DiaryStore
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
