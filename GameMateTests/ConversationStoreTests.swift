import XCTest
@testable import GameMate

@MainActor
final class ConversationStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("conversations-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testNewConversationBecomesCurrent() {
        let store = ConversationStore(root: tempDir)
        let id = store.newConversation()

        XCTAssertEqual(store.currentID, id)
        XCTAssertEqual(store.metas.first?.id, id)
    }

    func testSavingMessagesFillsTitleAndPreview() throws {
        let store = ConversationStore(root: tempDir)
        let id = store.newConversation()

        store.save([
            ChatMessage(role: .user, text: "帮我找附近的咖啡"),
            ChatMessage(role: .assistant, text: "星巴克步行 6 分钟")
        ], into: id)

        let meta = try XCTUnwrap(store.metas.first { $0.id == id })
        XCTAssertEqual(meta.title, "帮我找附近的咖啡")
        XCTAssertEqual(meta.preview, "星巴克步行 6 分钟")
        XCTAssertEqual(store.messages(for: id).count, 2)
    }

    /// 刚用过的排到最前面，列表顺序跟着「最近」走
    func testSavingMovesConversationToTop() {
        let store = ConversationStore(root: tempDir)
        let first = store.newConversation()
        let second = store.newConversation()
        XCTAssertEqual(store.metas.first?.id, second)

        store.save([ChatMessage(role: .user, text: "旧的那条")], into: first)

        XCTAssertEqual(store.metas.first?.id, first)
    }

    func testDeleteRemovesMessagesAndFallsBack() {
        let store = ConversationStore(root: tempDir)
        let first = store.newConversation()
        let second = store.newConversation()

        store.delete(second)

        XCTAssertFalse(store.metas.contains { $0.id == second })
        XCTAssertEqual(store.currentID, first)
        XCTAssertTrue(store.messages(for: second).isEmpty)
    }

    /// 老版本的单文件对话要搬成第一条，并且把旧文件删掉
    func testLegacyChatIsMigrated() throws {
        let legacy = tempDir.appendingPathComponent("assistant_chat.json")
        try JSONEncoder()
            .encode([ChatMessage(role: .user, text: "老的对话")])
            .write(to: legacy)

        let store = ConversationStore(root: tempDir)

        XCTAssertEqual(store.metas.count, 1)
        XCTAssertEqual(store.metas.first?.title, "老的对话")
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacy.path))
    }
}
