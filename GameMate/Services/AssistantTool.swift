import Foundation

enum ToolAccess: Equatable {
    case read
    case write
}

/// 工具执行时要用的本地状态
struct ToolContext {
    let settings: SettingsStore
    let todos: TodoStore
    let diary: DiaryStore
    let output: TurnOutput
    /// 上一条助手回答；用户说「把这段记下来」时用它兜底
    var lastAssistantText: String = ""
    /// 后台定时任务执行时不要往聊天界面塞卡片
    var suppressUI: Bool = false
}

/// 一个工具：描述、读写属性、执行体。
/// 注册在 `AssistantToolbox.all` 里，按名字分发，不再用 switch。
struct AssistantTool {
    let name: String
    let access: ToolAccess
    /// 直接放进请求的 tools 数组的形状
    let spec: [String: Any]
    /// 写操作在执行前问用户一句；返回 nil 表示这次不需要确认
    let confirmation: (@MainActor ([String: Any]) -> String?)?
    let run: @MainActor ([String: Any], ToolContext) async throws -> String

    /// 这次调用要不要确认，以及确认文案
    @MainActor
    func confirmationText(for arguments: [String: Any]) -> String? {
        guard let confirmation else { return nil }
        return confirmation(arguments)
    }
}

enum ToolError: LocalizedError {
    case timedOut

    var errorDescription: String? {
        switch self {
        case .timedOut: return "这次查得太久，先停一下"
        }
    }
}

/// 统一执行：12 秒超时、失败重试一次、错误压成 JSON 交给模型
@MainActor
enum ToolRunner {
    static let timeout: Double = 12

    static func run(
        _ tool: AssistantTool,
        arguments: [String: Any],
        context: ToolContext
    ) async -> String {
        var lastMessage = "工具执行失败"
        // 写操作重试可能写两遍，只给读操作第二次机会
        let attempts = tool.access == .write ? 1 : 2

        for _ in 0..<attempts {
            do {
                return try await withTimeout(timeout) {
                    try await tool.run(arguments, context)
                }
            } catch {
                lastMessage = error.localizedDescription
            }
        }

        return errorJSON(tool: tool.name, message: lastMessage)
    }

    static func errorJSON(tool: String, message: String) -> String {
        let payload: [String: Any] = ["tool": tool, "error": message]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"error\":\"工具执行失败\"}"
        }
        return text
    }

    /// 超时只取消工作，不等它自己结束；不响应取消的工具会跑完它自己的时限
    private static func withTimeout(
        _ seconds: Double,
        _ operation: @escaping @MainActor () async throws -> String
    ) async throws -> String {
        let deadline = Deadline()
        let work = Task { try await operation() }
        let timer = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            deadline.fired = true
            work.cancel()
        }
        defer { timer.cancel() }

        do {
            return try await work.value
        } catch {
            if deadline.fired {
                throw ToolError.timedOut
            }
            throw error
        }
    }

    private final class Deadline {
        var fired = false
    }
}
