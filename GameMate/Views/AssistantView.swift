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
    @State private var showClearConfirm = false
    @State private var sheet: AssistantSheet?
    @State private var speaker = SpeechSpeaker()
    @State private var hasKey = false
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
        guard hasKey || VolcanoConfig.isConfigured else {
            navigation.send(.present(.settings))
            return
        }
        speaker.stop()
        navigation.requestCall()
    }

    /// 小屏也留出气泡与右侧空白，别让长消息顶出屏幕
    private var bubbleMaxWidth: CGFloat {
        min(320, UIScreen.main.bounds.width - 88)
    }

    private static let scrollSpace = "assistant.chat.scroll"

    /// 顶部一行：名字和状态靠左，菜单靠右。比系统导航栏矮，也更像聊天工具
    private var chatHeader: some View {
        PageHeader(title: "鲸鱼", subtitle: statusLine) {
            HStack(spacing: Space.s) {
            // 图标电话太容易被当成装饰：这里直接写出「实时对话」，始终可见
            HeaderLabelButton(title: "实时对话", systemName: "phone.fill") {
                startCall()
            }
            .accessibilityLabel("和鲸鱼实时对话")

            Menu {
                Button {
                    navigation.send(.present(.settings))
                } label: {
                    Label("设置", systemImage: "gearshape")
                }
                Divider()
                Button {
                    sheet = .history
                } label: {
                    Label("对话历史", systemImage: "clock.arrow.circlepath")
                }
                Button {
                    model.startNewConversation()
                } label: {
                    Label("新对话", systemImage: "square.and.pencil")
                }
                if ProactiveBrief.isMutedToday() {
                    Button {
                        ProactiveBrief.unmute()
                        Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
                    } label: {
                        Label("恢复今天的提醒", systemImage: "bell")
                    }
                } else {
                    Button {
                        ProactiveBrief.muteToday()
                        // 立刻撤掉已经排好的通知，不然晚上照样会响
                        Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
                    } label: {
                        Label("今天别打扰", systemImage: "moon.zzz")
                    }
                }
                Divider()
                ShareLink(item: exportText) {
                    Label("导出对话", systemImage: "square.and.arrow.down")
                }
                .disabled(model.messages.isEmpty)
                Button {
                    sheet = .background
                } label: {
                    Label("更换聊天背景", systemImage: "photo.on.rectangle")
                }
                Button("清空对话", role: .destructive) {
                    showClearConfirm = true
                }
                .disabled(model.messages.isEmpty)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 46, height: 46)
                    .softControl(in: Circle())
                    .contentShape(Circle())
            }
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, ignoresSafeAreaEdges: .top)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.stroke.opacity(0.5))
                .frame(height: 0.5)
        }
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
                            keyPrompt
                        } else if model.messages.isEmpty {
                            emptyHint
                        }

                        ForEach(Array(model.messages.enumerated()), id: \.element.id) { index, message in
                            if index == 0
                                || !Calendar.current.isDate(message.date, inSameDayAs: model.messages[index - 1].date) {
                                dayDivider(message.date)
                            }
                            messageRow(message)
                        }

                        if !model.steps.isEmpty {
                            stepsCard
                        }

                        if !model.streamingText.isEmpty {
                            streamingBubble
                        }

                        if let note = model.toolNote {
                            toolNoteRow(note)
                        }

                        if model.isThinking && model.streamingText.isEmpty {
                            thinkingRow
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                            .background(
                                ScrollBottomAnchor(
                                    coordinateSpace: Self.scrollSpace,
                                    bottomEdgeY: ScrollMetrics.bottomEdgeY(
                                        totalHeight: viewport.size.height,
                                        safeAreaBottom: viewport.safeAreaInsets.bottom
                                    )
                                )
                            )
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, Space.m)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                // iOS 17 可用的贴底判断：底部锚点 + 命名坐标系，不再依赖 iOS 18 的滚动几何
                .coordinateSpace(name: Self.scrollSpace)
                .onPreferenceChange(ScrollNearBottomKey.self) { near in
                    if near != isNearBottom {
                        isNearBottom = near
                    }
                }
                .onChange(of: navigation.reselectCount) { _, _ in
                    guard navigation.selectedTab == .assistant else { return }
                    GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                        proxy.scrollTo("tabTop", anchor: .top)
                    }
                }
                // 不要在这里加全局点按手势：它会抢走文字长按拖选
                .onChange(of: model.messages.count) { _, _ in
                    // 新消息只有在用户本来就贴着底部，或自己刚发出去时才自动跳
                    if isNearBottom || model.messages.last?.role == .user {
                        scrollToBottom(proxy)
                    }
                }
                // 流式输出时如果用户已经往上翻，就别再把他拽回底部
                .onChange(of: model.isThinking) { _, _ in
                    if isNearBottom { scrollToBottom(proxy) }
                }
                .onChange(of: model.toolNote) { _, _ in
                    if isNearBottom { scrollToBottom(proxy) }
                }
                .onChange(of: model.streamingText) { _, _ in
                    guard isNearBottom else { return }
                    let now = Date()
                    guard now.timeIntervalSince(lastStreamScrollAt) > 0.15 else { return }
                    lastStreamScrollAt = now
                    // 流式增长时不做动画，避免 12.5Hz 的滚动动画互相叠加
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
                .onChange(of: model.activeConversationID) { _, _ in
                    // 等列表换完再跳，否则可能跳到上一段对话的底部
                    Task {
                        try? await Task.sleep(nanoseconds: 80_000_000)
                        jumpToBottom(proxy)
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    // 回前台时只在本来就贴着底部的情况下跳，别把正在翻历史的用户拽走
                    if phase == .active, isNearBottom { jumpToBottom(proxy) }
                }
                .task {
                    scrollProxy = proxy
                    // 等布局稳定再跳：恢复的对话第一次显示时容易停在最上面
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    jumpToBottom(proxy)
                }
                }
            }
            .background(chatBackground)
            .environment(\.openURL, OpenURLAction { url in
                // 地图链接直接交给系统地图，别的走内置浏览器
                if url.host?.contains("maps.apple.com") == true {
                    UIApplication.shared.open(url)
                } else {
                    sheet = .reading(ReadingLink(url))
                }
                return .handled
            })
            .safeAreaInset(edge: .top, spacing: 0) { chatHeader }
            // 撤销条和「回到最新」都放进底部 inset，跟随输入条/TabBar 一起让位，
            // 不再用固定 padding 浮在输入框或 Tab 上。
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if !isNearBottom {
                        jumpToLatestButton
                            .padding(.bottom, Space.s)
                            .transition(GMMotion.transition(reduceMotion: reduceMotion))
                    }

                    if let undoItem {
                        UndoBanner(text: undoItem.text) {
                            undoItem.restore()
                            GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                                self.undoItem = nil
                            }
                        }
                        .padding(.bottom, Space.s)
                        .transition(GMMotion.transition(reduceMotion: reduceMotion))
                    }

                    inputBar
                }
                .animation(
                    GMMotion.effective(GMMotion.standard, reduceMotion: reduceMotion),
                    value: isNearBottom
                )
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $sheet) { route in
                switch route {
                case .text(let selection):
                    TextSelectionSheet(text: selection.text)
                case .voice:
                    VoiceInputSheet(hint: "说出你的问题，说完自动发送") { text in
                        send(text)
                    }
                case .background:
                    ChatBackgroundSheet()
                case .history:
                    ConversationListView(model: model)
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
        .onDisappear {
            // 确认卡在离开这个页面后就看不见了，别让这一轮一直挂在那儿
            if model.pendingAction != nil {
                model.confirmPendingAction(false)
            }
        }
        .onChange(of: sheet?.id) { _, id in
            if id == nil { hasKey = model.hasAPIKey }
        }
        .onReceive(NotificationCenter.default.publisher(for: .assistantKeyChanged)) { _ in
            hasKey = model.hasAPIKey
        }
    }

    // MARK: - 背景

    private var chatBackground: some View {
        ChatBackgroundView()
    }

    // MARK: - 提示态

    private var keyPrompt: some View {
        VStack(spacing: Space.m) {
            Image(systemName: "key.horizontal.fill")
                .font(.system(size: 26))
                .foregroundStyle(Theme.tertiaryText)
            Text("还没有配置 DeepSeek API Key")
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
            Text("填好 Key 就能直接问我天气、榜单、资讯，还能让我帮你记待办")
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button("去设置里填写") {
                navigation.send(.present(.settings))
            }
            .font(.gmSection)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Space.l)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.accentFill))
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
        .card()
    }

    private var emptyHint: some View {
        VStack(spacing: Space.l) {
            Button {
                speaker.stop()
                sheet = .voice
            } label: {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.12))
                        .frame(width: 104, height: 104)
                    Circle()
                        .strokeBorder(Theme.accent.opacity(0.25), lineWidth: 1)
                        .frame(width: 124, height: 124)
                    Image(systemName: "waveform")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .buttonStyle(.plain)
            .disabled(!hasKey)
            .accessibilityLabel("点一下说话")

            VStack(spacing: 4) {
                Text(hasKey ? "点一下说话" : "先在设置里填 DeepSeek Key")
                    .font(.gmTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(hasKey ? "也可以直接在下面打字" : "填好之后就能开口问了")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            // 空态就给一个写明的实时对话入口，不要求用户先猜「长按波形」
            Button {
                startCall()
            } label: {
                Label("实时对话", systemImage: "phone.fill")
                    .font(.gmSection)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, Space.l)
                    .frame(minHeight: 44)
                    .glassPill(tint: Theme.accent)
                    .contentShape(Capsule())
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityHint("不用打字，直接和鲸鱼说话")

            VStack(spacing: Space.s) {
                ForEach(hints, id: \.self) { hint in
                    Button {
                        send(hint)
                    } label: {
                        HStack(spacing: Space.s) {
                            Image(systemName: "bubble.left")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.accent)
                            Text(hint)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Space.m)
                        .padding(.vertical, Space.s + 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            Color.clear
                                .softControl(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, Space.s)
        }
        .padding(.top, Space.xl)
        .frame(maxWidth: .infinity)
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

    // MARK: - 消息气泡

    /// 一条消息 = 气泡 + 它自己带的卡片 + 时间。卡片从消息里读，不再问当前这一轮出现过什么
    private func messageRow(_ message: ChatMessage) -> some View {
        let isUser = message.role == .user

        return VStack(alignment: isUser ? .trailing : .leading, spacing: Space.s) {
            if let trace = message.trace {
                traceRow(trace)
            }

            bubble(message)
                .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)

            if !isUser, !message.text.isEmpty {
                Button {
                    readAction(message.text)
                } label: {
                    Label(readLabel(message.text), systemImage: readIcon(message.text))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 12)
            }

            if !message.cards.isEmpty {
                VStack(spacing: Space.s) {
                    ForEach(Array(message.cards.enumerated()), id: \.offset) { _, card in
                        cardView(card)
                    }
                }
                .frame(maxWidth: 320, alignment: isUser ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            }

            if !message.places.isEmpty {
                PlaceCardView(places: message.places)
            }

            if !message.sources.isEmpty {
                sourceChips(message.sources)
            }

            HStack(spacing: Space.s) {
                Text(timeText(message.date))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)

                if !isUser {
                    messageMenu(message)
                }
            }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        }
    }

    /// 回答上方那行痕迹：让用户看见它做过什么
    private func traceRow(_ text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(Theme.accentAlt)
                .frame(width: 5, height: 5)

            Text(text)
                .font(.system(.caption))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 聊天里不放头像：气泡直接贴边，一行能多放两三个字
    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: 0) {
            if message.role == .assistant {
                bubbleBody(message)
                Spacer(minLength: 48)
            } else {
                Spacer(minLength: 48)
                bubbleBody(message)
            }
        }
    }

    private func bubbleBody(_ message: ChatMessage) -> some View {
        let isUser = message.role == .user

        return VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            SelectableMessageText(
                text: message.text,
                textColor: isUser ? UIColor(Theme.onAccent) : UIColor(Theme.textPrimary),
                maxWidth: bubbleMaxWidth
            )
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, Space.s + 4)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isUser ? AnyShapeStyle(Theme.bubbleOutgoing) : AnyShapeStyle(Theme.bubbleIncoming))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isUser ? Color.clear : Theme.stroke, lineWidth: 1)
                )
                .shadow(
                    color: isUser ? Theme.cardShadow : Theme.cardShadow,
                    radius: 6, x: 0, y: 2
                )
        }
    }

    private func messageMenu(_ message: ChatMessage) -> some View {
        Menu {
            ShareLink(item: message.text) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            Button {
                sheet = .text(SelectedText(text: message.text))
            } label: {
                Label("选择文本", systemImage: "text.cursor")
            }
            Button {
                UIPasteboard.general.string = message.text
            } label: {
                Label("复制全文", systemImage: "doc.on.doc")
            }
            Button {
                readAction(message.text)
            } label: {
                Label(readLabel(message.text), systemImage: readIcon(message.text))
            }
            Divider()
            Button {
                saveMessageToDiary(message)
            } label: {
                Label("记到日记", systemImage: "book.closed")
            }
            Button {
                saveMessageAsTodo(message)
            } label: {
                Label("存为待办", systemImage: "checklist")
            }
            Divider()
            Button(role: .destructive) {
                deleteWithUndo(message)
            } label: {
                Label("删除", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("回答操作")
    }

    /// 一次要做三件以上时，把步骤摊开：做一件划掉一件
    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(model.steps) { step in
                HStack(spacing: Space.s) {
                    Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13))
                        .foregroundStyle(step.done ? Theme.accentAlt : Theme.tertiaryText)

                    Text(step.title)
                        .font(.gmMeta)
                        .foregroundStyle(step.done ? Theme.secondaryText : Theme.textPrimary)

                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(corner: 12, padding: 0)
    }

    private var streamingBubble: some View {
        HStack(alignment: .top, spacing: 0) {
            // 流式阶段不解析链接：最终消息由 UITextView 的 dataDetectorTypes 负责，
            // 这里只做纯文本渲染，避免每 80ms 对整个增长中的文本做一次 URL 扫描。
            Text(model.streamingText + "▍")
                .font(.body)
                .lineSpacing(2)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.s + 4)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Theme.bubbleIncoming)
                )
            Spacer(minLength: 48)
        }
    }

    private func toolNoteRow(_ note: String) -> some View {
        HStack(spacing: Space.xs) {
            ProgressView()
                .controlSize(.mini)
                .tint(Theme.tertiaryText)
            Text(note)
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var thinkingRow: some View {
        HStack(spacing: Space.xs) {
            ProgressView()
                .controlSize(.mini)
                .tint(Theme.accentAlt)
            Text("正在思考…")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 输入条

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    private static let exportFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    private var exportText: String {
        model.messages.map { message in
            let who = message.role == .user ? "我" : "鲸鱼"
            return "[\(Self.exportFormatter.string(from: message.date))] \(who)：\(message.text)"
        }
        .joined(separator: "\n\n")
    }

    private func dayDivider(_ date: Date) -> some View {
        Text("\(dayText(date)) \(timeText(date))")
            .font(.system(.caption))
            .foregroundStyle(Theme.tertiaryText)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
    }

    private func dayText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        return Self.dayFormatter.string(from: date)
    }

    /// 来源折叠成一个入口：点开才看到具体网页，避免一排链接占地方、误触
    private func sourceChips(_ sources: [ChatSource]) -> some View {
        Menu {
            ForEach(sources) { source in
                Button {
                    sheet = .reading(ReadingLink(source.url))
                } label: {
                    Text(source.title.isEmpty ? chipTitle(source) : source.title)
                        .lineLimit(1)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "link")
                    .font(.system(size: 9, weight: .semibold))
                Text(sources.count == 1 ? "引用 1 个来源" : "引用 \(sources.count) 个来源")
                    .font(.system(.caption2).weight(.medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.clear.glassPill())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("引用来源")
    }

    private func chipTitle(_ source: ChatSource) -> String {
        let title = source.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty, title.count <= 12 { return title }

        let host = (source.url.host ?? "").replacingOccurrences(of: "www.", with: "")
        return host.isEmpty ? "来源" : host
    }

    @ViewBuilder
    private func cardView(_ card: ChatCard) -> some View {
        switch card {
        case .stock(let stock):
            StockCardView(card: stock)
        case .todo(let todo):
            TodoCardView(card: todo)
        case .diary(let diary):
            DiaryCardView(card: diary)
        case .weather(let weather):
            WeatherCardView(card: weather)
        }
    }

    /// 写操作要问一句：允许才执行，取消就当作没做过
    private func confirmationCard(_ pending: AssistantViewModel.PendingAction) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.s) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)

                Text(pending.prompt)
                    .font(.gmBody)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: Space.s) {
                Spacer(minLength: 0)

                Button("取消") {
                    model.confirmPendingAction(false)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("允许") {
                    model.confirmPendingAction(true)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(Theme.accent)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(corner: 14, padding: 0)
        .padding(.horizontal, Space.s)
        .padding(.top, Space.s)
    }

    private var jumpToLatestButton: some View {
        Button {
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

    private var inputBar: some View {
        VStack(spacing: 0) {
            if let pending = model.pendingAction {
                confirmationCard(pending)
            }

            if let error = model.errorMessage {
                Text(error)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s)
                    .padding(.top, Space.s)
            }

            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)

            HStack(alignment: .bottom, spacing: Space.s) {
                HStack(alignment: .bottom, spacing: 2) {
                    Image(systemName: "waveform")
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(hasKey ? Theme.accent : Theme.tertiaryText)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .onTapGesture {
                            guard hasKey else { return }
                            speaker.stop()
                            sheet = .voice
                        }
                        .onLongPressGesture(minimumDuration: 0.55) {
                            guard hasKey else { return }
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            startCall()
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("语音输入，长按实时对话")
                        .padding(.leading, 4)
                        .padding(.bottom, 4)

                    ZStack(alignment: .topLeading) {
                        if input.isEmpty {
                            Text("说点什么…")
                                .font(.gmBody)
                                .foregroundStyle(hasKey ? Theme.tertiaryText : Theme.tertiaryText.opacity(0.6))
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                        }

                        GrowingTextView(
                            text: $input,
                            isFocused: $inputFocused,
                            height: $inputHeight,
                            isEditable: hasKey,
                            onSubmit: submitInput
                        )
                        .frame(height: inputHeight)
                    }
                    .padding(.leading, Space.m)

                }
                .background {
                    Color.clear
                        .softInset(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                // 有文字时右侧是发送；空输入时才露出「+」打开能力面板
                if model.isThinking {
                    InputIconButton(systemName: "stop.fill") {
                        stopGenerating()
                    }
                } else if canSend {
                    InputIconButton(systemName: "arrow.up", filled: true) {
                        submitInput()
                    }
                    .accessibilityLabel("发送")
                } else {
                    InputIconButton(systemName: "plus", isEnabled: hasKey) {
                        hideKeyboard()
                        sheet = .capabilities
                    }
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - 动作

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

    private func readLabel(_ text: String) -> String {
        guard speaker.currentText == text else { return "朗读" }
        if speaker.isPreparing { return "准备中" }
        if speaker.isPaused { return "继续" }
        if speaker.isSpeaking { return "暂停" }
        return "朗读"
    }

    private func readIcon(_ text: String) -> String {
        guard speaker.currentText == text else { return "waveform" }
        if speaker.isPreparing { return "hourglass" }
        if speaker.isPaused { return "play.fill" }
        if speaker.isSpeaking { return "pause.fill" }
        return "waveform"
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

    /// 回车或键盘上的发送：把输入框里的文字交出去
    private func submitInput() {
        guard canSend else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let text = input
        input = ""
        inputFocused = false
        send(text)
    }

    private func send(_ text: String) {
        guard !isSending else { return }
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

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    /// 打开页面、切回前台或换会话时直接跳到底，不做动画
    private func jumpToBottom(_ proxy: ScrollViewProxy) {
        proxy.scrollTo("bottom", anchor: .bottom)
    }

    private func timeText(_ date: Date) -> String {
        Self.timeFormatter.string(from: date)
    }
}
