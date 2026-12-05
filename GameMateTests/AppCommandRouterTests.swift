import XCTest
@testable import GameMate

@MainActor
final class AppCommandRouterTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName = ""

    override func setUp() {
        super.setUp()
        suiteName = "AppCommandRouterTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testAskSelectsAssistantAndKeepsQuestionForUI() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let remaining = AppCommandRouter().route(
            .ask("今天几号"),
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        )

        XCTAssertEqual(navigation.selectedTab, .assistant)
        XCTAssertEqual(remaining, .ask("今天几号"))
    }

    func testFocusInputSelectsAssistantAndKeepsCommandForUI() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let remaining = AppCommandRouter().route(
            .focusInput,
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        )

        XCTAssertEqual(navigation.selectedTab, .assistant)
        XCTAssertEqual(remaining, .focusInput)
    }

    func testStartCallUsesOneTypedCallRoute() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let router = AppCommandRouter()

        router.route(.startCall, navigation: navigation, diary: stores.diary, todos: stores.todos)
        router.route(.startCall, navigation: navigation, diary: stores.diary, todos: stores.todos)

        XCTAssertEqual(navigation.selectedTab, .assistant)
        XCTAssertEqual(navigation.route, .call(origin: .assistant))
    }

    func testDiaryCommandWritesOnceAndIsConsumed() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let remaining = AppCommandRouter().route(
            .addDiary("  今天散步了  "),
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        )

        XCTAssertNil(remaining)
        XCTAssertEqual(stores.diary.entries.count, 1)
        XCTAssertEqual(stores.diary.entries.first?.text, "今天散步了")
    }

    func testTodoCommandWritesOnceAndSelectsNotes() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let remaining = AppCommandRouter().route(
            .addTodo(title: "  买牛奶  ", due: nil),
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        )

        XCTAssertNil(remaining)
        XCTAssertEqual(stores.todos.items.count, 1)
        XCTAssertEqual(stores.todos.items.first?.title, "买牛奶")
        XCTAssertEqual(navigation.selectedTab, .notes)
    }

    func testWhitespaceCommandsAreConsumedWithoutWriting() {
        let stores = makeStores()
        let navigation = AppNavigationModel(initialTab: .home, defaults: defaults)
        let router = AppCommandRouter()

        XCTAssertNil(router.route(
            .addDiary("   \n"),
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        ))
        XCTAssertNil(router.route(
            .addTodo(title: " \t ", due: nil),
            navigation: navigation,
            diary: stores.diary,
            todos: stores.todos
        ))
        XCTAssertTrue(stores.diary.entries.isEmpty)
        XCTAssertTrue(stores.todos.items.isEmpty)
    }

    private func makeStores() -> (diary: DiaryStore, todos: TodoStore) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("command-router-test-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: root)
        }
        return (
            DiaryStore(fileURL: root.appendingPathComponent("diary.json")),
            TodoStore(fileURL: root.appendingPathComponent("todos.json"), syncsReminders: false)
        )
    }
}
