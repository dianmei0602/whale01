import XCTest
@testable import GameMate

@MainActor
final class ToolRegistryTests: XCTestCase {

    func testRegistryHasTwentyOneUniqueTools() {
        let names = AssistantToolbox.all.map(\.name)

        XCTAssertEqual(names.count, 21)
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertTrue(names.contains("manage_todos"))
    }

    /// 注册表里的每个工具都必须出现在发给模型的描述里，
    /// 否则它能执行但模型不知道它存在
    func testEveryRegisteredToolIsAdvertised() {
        let advertised = AssistantToolbox.specs.compactMap { spec in
            (spec["function"] as? [String: Any])?["name"] as? String
        }

        XCTAssertEqual(Set(advertised), Set(AssistantToolbox.all.map(\.name)))
        XCTAssertEqual(advertised.count, AssistantToolbox.all.count)
    }

    /// 第三层补的工具都要真的进注册表，否则模型看不到
    func testActionToolsAreRegistered() {
        for name in ["get_stock", "manage_position", "write_diary", "update_todo", "set_alarm", "manage_alarms", "schedule_task", "manage_scheduled_tasks", "undo_last_action", "control_music", "open_screen"] {
            XCTAssertNotNil(AssistantToolbox.tool(named: name), "\(name) 没注册")
        }
    }

    /// 只有改用户数据的工具需要确认；查询类不应该打断对话
    func testOnlyUserDataWritesNeedConfirmation() {
        let writes = Set(AssistantToolbox.all.filter { $0.access == .write }.map(\.name))

        XCTAssertEqual(writes, ["manage_todos", "update_todo", "write_diary", "manage_position", "set_alarm", "manage_alarms", "schedule_task", "manage_scheduled_tasks", "undo_last_action"])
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

    /// 通话模式不带联网搜索，只保留本地/实时数据工具
    func testCallModeDoesNotAdvertiseWebSearch() {
        let names = AssistantToolbox.callSpecs.compactMap { spec in
            (spec["function"] as? [String: Any])?["name"] as? String
        }

        XCTAssertFalse(names.contains("web_search"))
        XCTAssertFalse(names.contains("fetch_url"))
        XCTAssertTrue(names.contains("get_weather"))
        XCTAssertEqual(names.count, AssistantToolbox.all.count - 2)
    }

    func testAlarmAsksWithTheResolvedTime() {
        let tool = AssistantToolbox.tool(named: "set_alarm")
        XCTAssertNotNil(tool)

        let prompt = tool?.confirmationText(for: ["time": "2026-11-30 07:00", "label": "起床"])
        XCTAssertEqual(prompt, "要在 11月30日 07:00 设一个闹钟（起床）吗？")
        // 时间解析不出来就交给工具报错，不弹空确认
        XCTAssertNil(tool?.confirmationText(for: ["time": "随便"]))
    }

    func testScheduledTaskAsksWithPrompt() {
        let tool = AssistantToolbox.tool(named: "schedule_task")
        XCTAssertNotNil(tool)

        XCTAssertEqual(
            tool?.confirmationText(for: ["prompt": "推荐今天的 AI 新闻", "schedule": "每天 08:00"]),
            "要创建定时任务「推荐今天的 AI 新闻」（每天 08:00）吗？"
        )
        XCTAssertNil(tool?.confirmationText(for: ["prompt": "  ", "schedule": "每天 08:00"]))
    }

    func testUnknownToolIsNotRegistered() {
        XCTAssertNil(AssistantToolbox.tool(named: "open_settings"))
    }

    func testReschedulingATodoAsksWithTheNewTime() {
        let tool = AssistantToolbox.tool(named: "update_todo")

        XCTAssertEqual(
            tool?.confirmationText(for: ["action": "reschedule", "query": "买牛奶", "due": "2026-11-29 20:00"]),
            "把「买牛奶」改到 2026-11-29 20:00？"
        )
        // 缺 query 时不弹卡，交给工具报错
        XCTAssertNil(tool?.confirmationText(for: ["action": "complete"]))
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
