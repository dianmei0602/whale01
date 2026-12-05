import Foundation

enum AssistantScrollTrigger: Equatable {
    case surfaceBecameVisible
    case conversationChanged
    case userMessageAdded
    case assistantMessageAdded
    case contentChanged
}

/// 进入聊天、换会话和用户主动发送时必须定位最新；流式内容只在用户本来就贴底时跟随。
enum AssistantChatScrollPolicy {
    static func shouldPinToLatest(
        for trigger: AssistantScrollTrigger,
        isNearBottom: Bool
    ) -> Bool {
        switch trigger {
        case .surfaceBecameVisible, .conversationChanged, .userMessageAdded:
            return true
        case .assistantMessageAdded, .contentChanged:
            return isNearBottom
        }
    }
}
