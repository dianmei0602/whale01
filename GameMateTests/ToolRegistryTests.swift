import XCTest
@testable import GameMate

@MainActor
final class ToolRegistryTests: XCTestCase {

    func testRegistryHasTenUniqueTools() {
        let names = AssistantToolbox.all.map(\.name)

        XCTAssertEqual(names.count, 10)
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertTrue(names.contains("manage_todos"))
    }

    /// 只有改用户数据的工具需要确认；查询类不应该打断对话
    func testOnlyTodoWriteNeedsConfirmation() {
        let writes = AssistantToolbox.all.filter { $0.access == .write }.map(\.name)

        XCTAssertEqual(writes, ["manage_todos"])
    }

    func testTodoAddAsksBeforeWriting() {
        let tool = AssistantToolbox.tool(named: "manage_todos")
        XCTAssertNotNil(tool)

        XCTAssertEqual(
            tool?.confirmationText(for: ["action": "add", "title": "交周报"]),
            "要加一条待办「交周报」吗？"
        )
        // 只是看列表，不该弹确认
        XCTAssertNil(tool?.confirmationText(for: ["action": "list"]))
        // 空标题交给工具自己报错，不要弹一张空确认卡
        XCTAssertNil(tool?.confirmationText(for: ["action": "add", "title": "   "]))
    }

    func testUnknownToolIsNotRegistered() {
        XCTAssertNil(AssistantToolbox.tool(named: "open_settings"))
    }

    func testErrorJSONKeepsToolAndMessage() throws {
        let text = ToolRunner.errorJSON(tool: "get_weather", message: "这次查得太久，先停一下")
        let data = try XCTUnwrap(text.data(using: .utf8))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(payload["tool"] as? String, "get_weather")
        XCTAssertEqual(payload["error"] as? String, "这次查得太久，先停一下")
    }

    /// 每个工具都要有能进请求的描述，否则模型看不到它
    func testEveryToolHasSpec() {
        for tool in AssistantToolbox.all {
            let function = tool.spec["function"] as? [String: Any]
            XCTAssertEqual(function?["name"] as? String, tool.name, "\(tool.name) 的描述对不上")
            XCTAssertNotNil(function?["description"] as? String)
        }
    }
}
