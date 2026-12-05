import AppIntents
import Foundation
import Observation

/// 从快捷指令、聚焦搜索或 Siri 递进来的一条指令。
/// 意图只负责把它放进桥里，App 打开后由界面消费——这样写入走的是同一个 store。
enum PendingCommand: Equatable {
    case ask(String)
    case addTodo(title: String, due: String?)
    case addDiary(String)
    case startCall
    /// 只打开对话页并把光标放进输入框（意图没带问题时）
    case focusInput
}

@MainActor
@Observable
final class CommandBridge {
    static let shared = CommandBridge()

    var pending: PendingCommand?

    private init() {}
}

// MARK: - 意图

struct AskWhaleIntent: AppIntent {
    static let title: LocalizedStringResource = "问鲸鱼"
    static let description: IntentDescription? = IntentDescription("把一个问题交给鲸鱼，打开 App 直接问。")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "问题", description: "想问什么")
    var question: String

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        CommandBridge.shared.pending = trimmed.isEmpty ? .focusInput : .ask(trimmed)
        return .result()
    }
}

struct AddTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "记一条待办"
    static let description: IntentDescription? = IntentDescription("把一句话记进鲸鱼的待办，可以带时间。")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "内容")
    var title: String

    @Parameter(title: "时间", description: "可以写「明天下午三点」，留空表示不限时间")
    var due: String?

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        CommandBridge.shared.pending = .addTodo(title: title, due: due)
        return .result()
    }
}

struct AddDiaryIntent: AppIntent {
    static let title: LocalizedStringResource = "记一则日记"
    static let description: IntentDescription? = IntentDescription("把一段话记成今天的日记。")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "内容")
    var text: String

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            CommandBridge.shared.pending = .addDiary(trimmed)
        }
        return .result()
    }
}

struct StartCallIntent: AppIntent {
    static let title: LocalizedStringResource = "和鲸鱼通话"
    static let description: IntentDescription? = IntentDescription("打开 App，直接开始免提语音通话。")
    static var openAppWhenRun: Bool { true }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        CommandBridge.shared.pending = .startCall
        return .result()
    }
}

// MARK: - 快捷指令

struct WhaleShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskWhaleIntent(),
            phrases: [
                "问\(.applicationName)",
                "问问\(.applicationName)"
            ],
            shortTitle: "问鲸鱼",
            systemImageName: "bubble.left.and.bubble.right.fill"
        )

        AppShortcut(
            intent: AddDiaryIntent(),
            phrases: [
                "用\(.applicationName)记日记",
                "让\(.applicationName)记一则日记"
            ],
            shortTitle: "记日记",
            systemImageName: "book.closed.fill"
        )

        AppShortcut(
            intent: StartCallIntent(),
            phrases: [
                "和\(.applicationName)通话",
                "用\(.applicationName)打个语音电话"
            ],
            shortTitle: "和鲸鱼通话",
            systemImageName: "waveform"
        )

        AppShortcut(
            intent: AddTodoIntent(),
            phrases: [
                "用\(.applicationName)记一条待办",
                "让\(.applicationName)记一条待办"
            ],
            shortTitle: "记一条待办",
            systemImageName: "checklist"
        )
    }
}
