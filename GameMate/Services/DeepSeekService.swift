import Foundation

enum DeepSeekError: LocalizedError {
    case missingKey
    case unauthorized
    case badResponse(Int, String)
    case emptyReply
    case toolLoopExceeded

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "还没有配置 DeepSeek API Key"
        case .unauthorized:
            return "API Key 无效或已过期"
        case .badResponse(let code, let message):
            return "模型返回 \(code)：\(message)"
        case .emptyReply:
            return "模型没有返回内容"
        case .toolLoopExceeded:
            return "工具调用次数过多，换个说法再试试"
        }
    }
}

struct DeepSeekReply {
    struct ToolCall {
        let id: String
        let name: String
        let arguments: String
    }

    let text: String?
    let toolCalls: [ToolCall]
}

enum DeepSeekService {
    // /models 现在列出的是 deepseek-flash 和 deepseek-v4-pro；
    // deepseek-chat 作为旧别名仍然可用但会被路由到 flash，这里直接用显式 id
    static let modelName = "deepseek-flash"

    static func complete(apiKey: String, messages: [[String: Any]], tools: [[String: Any]]) async throws -> DeepSeekReply {
        guard !apiKey.isEmpty else { throw DeepSeekError.missingKey }
        guard let url = URL(string: "https://api.deepseek.com/chat/completions") else {
            throw DeepSeekError.badResponse(0, "接口地址无效")
        }

        var body: [String: Any] = [
            "model": modelName,
            "messages": messages,
            "stream": false,
            "temperature": 0.7
        ]
        if !tools.isEmpty {
            body["tools"] = tools
            body["tool_choice"] = "auto"
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        if status == 401 { throw DeepSeekError.unauthorized }

        if status >= 400 {
            var message = "HTTP \(status)"
            let parsed = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            if let error = parsed?["error"] as? [String: Any],
               let text = error["message"] as? String {
                message = text
            }
            throw DeepSeekError.badResponse(status, message)
        }

        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else {
            throw DeepSeekError.emptyReply
        }

        let rawText = (message["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = (rawText?.isEmpty == false) ? rawText : nil

        var calls: [DeepSeekReply.ToolCall] = []
        if let rawCalls = message["tool_calls"] as? [[String: Any]] {
            for raw in rawCalls {
                guard let id = raw["id"] as? String,
                      let function = raw["function"] as? [String: Any],
                      let name = function["name"] as? String else { continue }
                calls.append(
                    DeepSeekReply.ToolCall(
                        id: id,
                        name: name,
                        arguments: (function["arguments"] as? String) ?? "{}"
                    )
                )
            }
        }

        return DeepSeekReply(text: text, toolCalls: calls)
    }

    /// 设置页的「测试连接」用：发一条最短的请求，不需要工具
    static func test(apiKey: String) async throws -> String {
        let reply = try await complete(
            apiKey: apiKey,
            messages: [["role": "user", "content": "回复两个字：可用"]],
            tools: []
        )
        return reply.text ?? "已连接"
    }
}