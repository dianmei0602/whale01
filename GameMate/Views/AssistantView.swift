import SwiftUI
import UIKit
import Combine

struct AssistantView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @Environment(AssistantViewModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bridge = CommandBridge.shared
    @State private var navigation = AppNavigationModel.shared
    @State private var input = ""
    @State private var sendTask: Task<Void, Never>?
    @State private var inputFocused = false
    /// 输入框实际高度：由 GrowingTextView 量出来，避免 UITextView 把整屏撑满
    @State private var inputHeight: CGFloat = 40
    /// 发送中的同步标记：回车连按两次也只发一条
    @State private var isSending = false
    /// 用户是不是正停在最新一条附近；回前台时据此决定要不要跳底
    @State private var isNearBottom = true
    /// 流式输出时给滚动降温，避免每个 delta 都触发一次滚动动画
    @State private var lastStreamScrollAt = Date.distantPast
    @State private var scrollProxy: ScrollViewProxy?
    /// 进入聊天或换会话时请求一次无条件定位，布局完成后再执行
    @State private var latestScrollRequest = 0
    @State private var showClearConfirm = false
    @State private var sheet: AssistantSheet?
    @State private var speaker = SpeechSpeaker()
    @State private var hasKey = false
    @State private var isProactiveMuted = ProactiveBrief.isMutedToday()
    @State private var cachedExportText = ""
    /// 删除后给四秒撤销机会，比二次确认轻
    @State private var undoItem: UndoItem?

    private struct SelectedText: Identifiable {
        let id = UUID()
        let text: String
    }

    private enum AssistantSheet: Identifiable {
        case text(SelectedText)
        case voice
        case background
        case history
        case capabilities
        case reading(ReadingLink)

        var id: String {
            switch self {
            case .text(let value): return "text-\(value.id)"
            case .voice: return "voice"
            case .background: return "background"
            case .history: return "history"
            case .capabilities: return "capabilities"
            case .reading(let link): return "reading-\(link.id)"
            }
        }
    }

    private struct UndoItem: Identifiable {
        let id = UUID()
        let text: String
        let restore: () -> Void
    }

    private var canSend: Bool {
        hasKey
            && !isSending
            && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !model.isThinking
    }

    /// 顶栏副标题：在干活时显示当前步骤，闲下来显示上一轮查了几个来源
    private var statusLine: String {
        if model.isThinking {
            return model.toolNote ?? "正在想…"
        }

        let sources = model.messages.last(where: { $0.role == .assistant })?.sources.count ?? 0
        return sources > 0 ? "在线 · 刚查过 \(sources) 个来源" : "在线"
    }

    private var hints: [String] {
        let city = settings.place.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let weather = city.isEmpty ? "今天天气怎么样？" : "今天\(city)天气怎么样？"
        return [
            weather,
            "我还有什么没做完的？",
            "回顾一下我这周写的日记",
            "帮我记一条待办：晚上八点打副本"
        ]
    }

    private static let exportFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    private func refreshExportText() {
        cachedExportText = model.messages.map { message in
            let who = message.role == .user ? "我" : "鲸鱼"
            return "[\(Self.exportFormatter.string(from: message.date))] \(who)：\(message.text)"
        }
        .joined(separator: "\n\n")
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                GeometryReader { viewport in
                    ScrollView {
                        LazyVStack(spacing: Space.s) {
                            Color.clear
                                .frame(height: 0)
                                .id("tabTop")

                            if !hasKey {
                                AssistantKeyPrompt(onOpenSettings: openSettings)
                            } else if model.messages.isEmpty {
                                AssistantEmptyState(
                                    hasKey: hasKey,
                                    suggestions: hints,
                                    onVoiceTap: openVoiceInput,
                                    onStartCall: startCall,
                                    onSelectSuggestion: { text in send(text) }
                                )
                            }

                            AssistantMessageList(
                                messages: model.messages,
                                steps: model.steps,
                                streamingText: model.streamingText,
                                toolNote: model.toolNote,
                                isThinking: model.isThinking,
                                speaker: speaker,
                                onRead: readAction,
                                onSelectText: openTextSelection,
                                onSaveToDiary: saveMessageToDiary,
                                onSaveAsTodo: saveMessageAsTodo,
                                onDelete: deleteWithUndo,
                                onOpenSource: openReading
                            )

                            Color.clear
                                .frame(height: 1)
                                .id("bottom")
                                .background(
                                    ScrollBottomAnchor(
                                        coordinateSpace: Self.scrollSpace,
                                        bottomEdgeY: viewport.size.height
                                    )
                                )
                        }
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.m)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    // GeometryReader 已位于 safeAreaInset 内，viewport.size.height 即真实可视高度
                    .coordinateSpace(name: Self.scrollSpace)
                    .onPreferenceChange(ScrollBottomYKey.self) { bottomY in
                        let near: Bool
                        if model.messages.isEmpty {
                            near = true
                        } else {
                            near = ScrollMetrics.nextNearBottom(
                                currentlyNear: isNearBottom,
                                bottomY: bottomY,
                                viewportHeight: viewport.size.height
                            )
                        }
                        if near != isNearBottom {
                            isNearBottom = near
                        }
                    }
                    // 浮在滚动区底部而非放进 safeAreaInset：显隐时绝不改变 ScrollView 高度，彻底消除拉动抖动
                    .overlay(alignment: .bottom) {
                        VStack(spacing: Space.s) {
                            if !isNearBottom && !model.messages.isEmpty {
                                jumpToLatestButton
                                    .transition(GMMotion.transition(reduceMotion: reduceMotion))
                            }

                            if let undoItem {
                                UndoBanner(text: undoItem.text) {
                                    undoItem.restore()
                                    GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                                        self.undoItem = nil
                                    }
                                }
                                .transition(GMMotion.transition(reduceMotion: reduceMotion))
                            }
                        }
                        .padding(.bottom, Space.s)
                        .animation(
                            GMMotion.effective(GMMotion.standard, reduceMotion: reduceMotion),
                            value: isNearBottom
                        )
                        .animation(
                            GMMotion.effective(GMMotion.snappy, reduceMotion: reduceMotion),
                            value: undoItem?.id
                        )
                    }
                    .onChange(of: navigation.reselectCount) { _, _ in
                        guard navigation.selectedTab == .assistant else { return }
                        GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                            proxy.scrollTo("tabTop", anchor: .top)
                        }
                    }
                    // 不要在这里加全局点按手势：它会抢走文字长按拖选
                    .onChange(of: model.messages.count) { _, _ in
                        refreshExportText()
                        let trigger: AssistantScrollTrigger = model.messages.last?.role == .user
                            ? .userMessageAdded
                            : .assistantMessageAdded
                        if AssistantChatScrollPolicy.shouldPinToLatest(
                            for: trigger,
                            isNearBottom: isNearBottom
                        ) {
                            scrollToBottom(proxy)
                        }
                    }
                    // 流式输出时如果用户已经往上翻，就别再把他拽回底部
                    .onChange(of: model.isThinking) { _, thinking in
                        if !thinking {
                            refreshExportText()
                        }
                        if AssistantChatScrollPolicy.shouldPinToLatest(
                            for: .contentChanged,
                            isNearBottom: isNearBottom
                        ) {
                            scrollToBottom(proxy)
                        }
                    }
                    .onChange(of: model.toolNote) { _, _ in
                        if AssistantChatScrollPolicy.shouldPinToLatest(
                            for: .contentChanged,
                            isNearBottom: isNearBottom
                        ) {
                            scrollToBottom(proxy)
                        }
                    }
                    .onChange(of: model.streamingText) { _, _ in
                        guard AssistantChatScrollPolicy.shouldPinToLatest(
                            for: .contentChanged,
                            isNearBottom: isNearBottom
                        ) else {
                            return
                        }
                        let now = Date()
                        guard now.timeIntervalSince(lastStreamScrollAt) > 0.15 else { return }
                        lastStreamScrollAt = now
                        // 流式增长时不做动画，避免 12.5Hz 的滚动动画互相叠加
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                    .onChange(of: model.activeConversationID) { _, _ in
                        refreshExportText()
                        guard AssistantChatScrollPolicy.shouldPinToLatest(
                            for: .conversationChanged,
                            isNearBottom: isNearBottom
                        ) else {
                            return
                        }
                        requestLatestScroll()
                    }
                    .onChange(of: navigation.selectedTab) { _, tab in
                        guard tab == .assistant else { return }
                        requestLatestScroll()
                    }
                    .onChange(of: inputHeight) { _, _ in
                        if isNearBottom { jumpToBottom(proxy) }
                    }
                    .onChange(of: model.pendingAction?.id) { _, id in
                        if id != nil, isNearBottom { scrollToBottom(proxy) }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        guard phase == .active else { return }
                        isProactiveMuted = ProactiveBrief.isMutedToday()
                        // 回前台时只在本来就贴着底部的情况下跳，别把正在翻历史的用户拽走
                        if isNearBottom { jumpToBottom(proxy) }
                    }
                    .onChange(of: latestScrollRequest) { _, _ in
                        scheduleLatestScroll(proxy)
                    }
                    .task {
                        scrollProxy = proxy
                        if navigation.selectedTab == .assistant {
                            requestLatestScroll()
                        }
                    }
                }
            }
            .background(ChatBackgroundView())
            .environment(\.openURL, OpenURLAction { url in
                // 地图链接直接交给系统地图，别的走内置浏览器
                if url.host?.contains("maps.apple.com") == true {
                    UIApplication.shared.open(url)
                } else {
                    sheet = .reading(ReadingLink(url))
                }
                return .handled
            })
            .safeAreaInset(edge: .top, spacing: 0) {
                AssistantChatHeader(
                    title: "鲸鱼",
                    statusLine: statusLine,
                    isMutedToday: isProactiveMuted,
                    hasMessages: !model.messages.isEmpty,
                    exportText: cachedExportText,
                    onStartCall: startCall,
                    onOpenSettings: openSettings,
                    onOpenHistory: openHistory,
                    onNewConversation: startNewConversation,
                    onToggleProactiveMute: toggleProactiveMute,
                    onOpenBackground: openBackground,
                    onRequestClear: requestClear
                )
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                AssistantComposer(
                    input: $input,
                    inputFocused: $inputFocused,
                    inputHeight: $inputHeight,
                    hasKey: hasKey,
                    isThinking: model.isThinking,
                    canSend: canSend,
                    pendingAction: model.pendingAction,
                    errorMessage: model.errorMessage,
                    onConfirmPending: { approved in
                        model.confirmPendingAction(approved)
                    },
                    onStop: stopGenerating,
                    onSubmit: submitInput,
                    onVoiceTap: startCall,
                    onDictationTap: openVoiceInput,
                    onOpenCapabilities: openCapabilities,
                    onQuickPrompt: { prompt in
                        send(prompt)
                    }
                )
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $sheet) { route in
                switch route {
                case .text(let selection):
                    TextSelectionSheet(text: selection.text)
                case .voice:
                    VoiceInputSheet(hint: "说完填进输入框，确认后再发送") { text in
                        input = text
                        inputFocused = false
                        hideKeyboard()
                    }
                case .background:
                    ChatBackgroundSheet()
                case .history:
                    ConversationListView(model: model)
                        .onDisappear {
                            // 历史列表切换会话后，等 Sheet 真正退场再定位新会话底部
                            requestLatestScroll()
                        }
                case .capabilities:
                    CapabilitySheet { prompt in
                        send(prompt)
                    }
                case .reading(let link):
                    SafariView(url: link.url)
                        .ignoresSafeArea()
                }
            }
        }
        .alert("清空对话？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                speaker.stop()
                model.clear()
            }
        } message: {
            Text("这段对话的所有消息会被删除，不能撤销。")
        }
        .task {
            hasKey = model.hasAPIKey
            isProactiveMuted = ProactiveBrief.isMutedToday()
            refreshExportText()
            consumePendingQuestion()
            // CI 端到端测试用：带 -askAssistant 时自动问一句。
            // 用「最后一条不是同一句」判断，而不是 messages.isEmpty——
            // 对话会从磁盘恢复，用 isEmpty 会让第二次启动问不出去
            if hasKey,
               let question = AssistantViewModel.launchQuestion,
               model.messages.last?.text != question {
                send(question)
            }
        }
        .onChange(of: bridge.pending) { _, _ in
            consumePendingQuestion()
        }
        .onChange(of: navigation.selectedTab) { _, _ in
            consumePendingQuestion()
        }

        .onChange(of: sheet?.id) { _, id in
            if id == nil {
                hasKey = model.hasAPIKey
            } else {
                inputFocused = false
                hideKeyboard()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .assistantKeyChanged)) { _ in
            hasKey = model.hasAPIKey
        }
    }

    private static let scrollSpace = "assistant.chat.scroll"



    private var jumpToLatestButton: some View {
        Button {
            isNearBottom = true
            GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                scrollProxy?.scrollTo("bottom", anchor: .bottom)
            }
        } label: {
            Label("回到最新", systemImage: "arrow.down")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .glassPill()
                .contentShape(Capsule())
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel("回到最新消息")
    }

    /// 快捷指令带来的问题：有 Key 直接问，没 Key 先放进输入框，别把用户的话弄丢
    private func consumePendingQuestion() {
        guard navigation.selectedTab == .assistant,
              let command = bridge.pending else { return }

        switch command {
        case .ask(let text):
            bridge.pending = nil
            guard hasKey else {
                input = text
                return
            }
            send(text)

        case .focusInput:
            bridge.pending = nil
            if hasKey {
                inputFocused = true
            }

        case .addTodo, .addDiary:
            // 由 AppShell 写进 store，这里不掺和
            break

        case .startCall:
            // 由 AppShell 转成类型化路由，避免每个页面各开一次通话
            break
        }
    }

    private func startCall() {
        guard VolcanoConfig.isConfigured else {
            navigation.send(.present(.settings))
            return
        }
        inputFocused = false
        hideKeyboard()
        speaker.stop()
        navigation.requestCall()
    }

    private func openSettings() {
        navigation.send(.present(.settings))
    }

    private func openHistory() {
        sheet = .history
    }

    private func startNewConversation() {
        model.startNewConversation()
    }

    private func toggleProactiveMute() {
        if ProactiveBrief.isMutedToday() {
            ProactiveBrief.unmute()
        } else {
            ProactiveBrief.muteToday()
        }
        isProactiveMuted = ProactiveBrief.isMutedToday()
        // 立刻同步已经排好的通知，不然晚上照样会响
        Task {
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
        }
    }

    private func openBackground() {
        sheet = .background
    }

    private func requestClear() {
        showClearConfirm = true
    }

    private func openVoiceInput() {
        guard hasKey else { return }
        inputFocused = false
        hideKeyboard()
        speaker.stop()
        sheet = .voice
    }

    private func openCapabilities() {
        hideKeyboard()
        sheet = .capabilities
    }

    private func openTextSelection(_ text: String) {
        sheet = .text(SelectedText(text: text))
    }

    private func openReading(_ url: URL) {
        sheet = .reading(ReadingLink(url))
    }

    private func readAction(_ text: String) {
        if speaker.currentText == text {
            if speaker.isPreparing {
                speaker.stop()
            } else if speaker.isPaused {
                speaker.resume()
            } else if speaker.isSpeaking {
                speaker.pause()
            } else {
                speaker.speak(text)
            }
        } else {
            speaker.speak(text)
        }
    }

    /// 把这条回答直接记进今天的日记，四秒内可以撤销
    private func saveMessageToDiary(_ message: ChatMessage) {
        let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        var entry = DiaryEntry()
        entry.text = text
        diary.add(entry)
        showUndo("已记到日记") {
            diary.remove(id: entry.id)
        }
    }

    /// 把这条回答存成待办：第一行当标题，全文放备注
    private func saveMessageAsTodo(_ message: ChatMessage) {
        let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let firstLine = (text.components(separatedBy: .newlines).first ?? text)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var item = TodoItem()
        item.title = firstLine.count > 40 ? String(firstLine.prefix(40)) : firstLine
        item.notes = text
        todos.add(item)
        showUndo("已存为待办") {
            todos.remove(id: item.id)
        }
    }

    private func deleteWithUndo(_ message: ChatMessage) {
        guard let index = model.messages.firstIndex(where: { $0.id == message.id }) else { return }
        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { model.delete(message) }
        showUndo("已删除一条回复") {
            model.insert(message, at: index)
        }
    }

    private func showUndo(_ text: String, restore: @escaping () -> Void) {
        let item = UndoItem(text: text, restore: restore)
        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { undoItem = item }
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if undoItem?.id == item.id {
                GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) { undoItem = nil }
            }
        }
    }

    /// 回车或键盘上的发送：把输入框里的文字交出去并收起键盘
    private func submitInput() {
        guard canSend else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let text = input
        input = ""
        send(text)
    }

    private func send(_ text: String) {
        guard !isSending else { return }
        inputFocused = false
        hideKeyboard()
        isSending = true
        sendTask?.cancel()
        sendTask = Task { @MainActor in
            defer { isSending = false }
            speaker.stop()
            await model.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: false,
                speaker: speaker
            )
        }
    }

    private func stopGenerating() {
        sendTask?.cancel()
        sendTask = nil
        speaker.stop()
    }

    private func requestLatestScroll() {
        latestScrollRequest &+= 1
    }

    private func scheduleLatestScroll(_ proxy: ScrollViewProxy) {
        Task { @MainActor in
            await Task.yield()
            guard navigation.selectedTab == .assistant else { return }
            jumpToBottom(proxy)

            // TabView/Sheet 退场后还会再走一轮布局；第二次定位覆盖长列表首次只渲染部分行的情况
            await Task.yield()
            guard navigation.selectedTab == .assistant else { return }
            jumpToBottom(proxy)
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    /// 打开页面、切回前台或换会话时直接跳到底，不做动画
    private func jumpToBottom(_ proxy: ScrollViewProxy) {
        proxy.scrollTo("bottom", anchor: .bottom)
    }
}
