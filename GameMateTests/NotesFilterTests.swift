import XCTest
@testable import GameMate

final class NotesFilterTests: XCTestCase {
    func testFilterTodosByKindAndKeyword() {
        let active = TodoItem(title: "买咖啡豆", notes: "深烘", isDone: false)
        let done = TodoItem(title: "整理周报", notes: "已发送给团队", isDone: true)
        let items = [active, done]

        XCTAssertEqual(NotesFilter.filterTodos(items, kind: .all, query: "").map(\.id), [active.id, done.id])
        XCTAssertEqual(NotesFilter.filterTodos(items, kind: .activeTodos, query: "").map(\.id), [active.id])
        XCTAssertEqual(NotesFilter.filterTodos(items, kind: .completedTodos, query: "").map(\.id), [done.id])
        XCTAssertTrue(NotesFilter.filterTodos(items, kind: .diary, query: "").isEmpty)
        XCTAssertEqual(NotesFilter.filterTodos(items, kind: .all, query: "深烘").map(\.id), [active.id])
        XCTAssertEqual(NotesFilter.filterTodos(items, kind: .all, query: "周报").map(\.id), [done.id])
    }

    func testFilterDiaryByKindAndKeyword() {
        let first = DiaryEntry(text: "西湖散步\n今天天气不错")
        let second = DiaryEntry(text: "打副本\n和朋友通关了")
        let entries = [first, second]

        XCTAssertEqual(NotesFilter.filterDiary(entries, kind: .all, query: "").count, 2)
        XCTAssertEqual(NotesFilter.filterDiary(entries, kind: .diary, query: "西湖").map(\.id), [first.id])
        XCTAssertEqual(NotesFilter.filterDiary(entries, kind: .all, query: "通关").map(\.id), [second.id])
        XCTAssertTrue(NotesFilter.filterDiary(entries, kind: .activeTodos, query: "").isEmpty)
        XCTAssertTrue(NotesFilter.filterDiary(entries, kind: .completedTodos, query: "").isEmpty)
    }
}
