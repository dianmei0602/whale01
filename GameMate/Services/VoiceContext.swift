import Foundation

/// 实时语音里已经完成的一轮对话。
struct VoiceTurn: Sendable, Equatable {
    let user: String
    let assistant: String
}

/// 把最近几轮语音对话交给本地工具链，解决「把刚才说的记下来」指代不到的问题。
struct VoiceContext: Sendable {
    let turns: [VoiceTurn]
    let lastAssistantReply: String

    static let empty = VoiceContext(turns: [], lastAssistantReply: "")

    var promptText: String {
        turns.map { turn in
            "用户：\(turn.user)\n鲸鱼：\(turn.assistant)"
        }
        .joined(separator: "\n")
    }
}