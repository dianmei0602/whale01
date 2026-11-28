import SwiftUI
import UIKit
import Combine

struct AssistantView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var model = AssistantViewModel()
    @State private var input = ""
    @State private var showVoice = false
    @State private var reading: ReadingLink?
    @State private var sendTask: Task<Void, Never>?
    @State private var showBackgroundSheet = false
    @State private var showHistory = false
    @State private var speaker = SpeechSpeaker()
    @State private var showSettings = false
    @State private var hasKey = false

    private var canSend: Bool {
        hasKey && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.isThinking
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: Space.m) {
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
                    }
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.m)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.immediately)
                .dismissKeyboardOnTap()
                .onChange(of: model.messages.count) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.isThinking) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.toolNote) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.streamingText) { _, _ in scrollToBottom(proxy) }
            }
            .background(chatBackground)
            .environment(\.openURL, OpenURLAction { url in
                // 地图链接直接交给系统地图，别的走内置浏览器
                if url.host?.contains("maps.apple.com") == true {
                    UIApplication.shared.open(url)
                } else {
                    reading = ReadingLink(url)
                }
                return .handled
            })
            .safeAreaInset(edge: .bottom) { inputBar }
            .navigationTitle("鲸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showHistory = true
                        } label: {
                            Label("对话记录", systemImage: "clock.arrow.circlepath")
                        }
                        Button {
                            model.startNewConversation()
                        } label: {
                            Label("新对话", systemImage: "square.and.pencil")
                        }
                        Divider()
                        ShareLink(item: exportText) {
                            Label("导出对话", systemImage: "square.and.arrow.down")
                        }
                        .disabled(model.messages.isEmpty)
                        Button {
                            showBackgroundSheet = true
                        } label: {
                            Label("更换聊天背景", systemImage: "photo.on.rectangle")
                        }
                        Button("清空对话", role: .destructive) {
                            speaker.stop()
                            model.clear()
                        }
                        .disabled(model.messages.isEmpty)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showVoice) {
                VoiceInputSheet(hint: "说出你的问题，说完自动发送") { text in
                    send(text)
                }
            }
            .sheet(isPresented: $showBackgroundSheet) {
                ChatBackgroundSheet()
            }
            .sheet(isPresented: $showHistory) {
                ConversationListView(model: model)
            }
            .sheet(item: $reading) { link in
                SafariView(url: link.url)
                    .ignoresSafeArea()
            }
        }
        .task {
            hasKey = model.hasAPIKey
            await model.deliverBriefIfDue(todos: todos, diary: diary)
            // CI 端到端测试用：带 -askAssistant 时自动问一句。
            // 用「最后一条不是同一句」判断，而不是 messages.isEmpty——
            // 对话会从磁盘恢复，用 isEmpty 会让第二次启动问不出去
            if hasKey,
               let question = AssistantViewModel.launchQuestion,
               model.messages.last?.text != question {
                send(question)
            }
        }
        .onChange(of: showSettings) { _, presented in
            if !presented { hasKey = model.hasAPIKey }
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
                showSettings = true
            }
            .font(.gmSection)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .background(Capsule().fill(Theme.accent))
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
                showVoice = true
            } label: {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.12))
                        .frame(width: 104, height: 104)
                    Circle()
                        .strokeBorder(Theme.accent.opacity(0.25), lineWidth: 1)
                        .frame(width: 124, height: 124)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 38, weight: .semibold))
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
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Theme.card)
                        )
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
        [
            "今天上海天气怎么样？",
            "我还有什么没做完的？",
            "回顾一下我这周写的日记",
            "帮我记一条待办：晚上八点打副本"
        ]
    }

    // MARK: - 消息气泡

    /// 一条消息 = 气泡 + 它自己带的卡片 + 时间。卡片从消息里读，不再问当前这一轮出现过什么
    private func messageRow(_ message: ChatMessage) -> some View {
        let isUser = message.role == .user
        let indent: CGFloat = 50

        return VStack(alignment: isUser ? .trailing : .leading, spacing: Space.s) {
            bubble(message)

            if !message.cards.isEmpty {
                VStack(spacing: Space.s) {
                    ForEach(Array(message.cards.enumerated()), id: \.offset) { _, card in
                        cardView(card)
                    }
                }
                .padding(.leading, isUser ? 0 : indent)
            }

            if !message.places.isEmpty {
                PlaceCardView(places: message.places)
                    .padding(.leading, isUser ? 0 : indent)
            }

            if !message.sources.isEmpty {
                sourcesCard(message.sources)
                    .padding(.leading, isUser ? 0 : indent)
            }

            HStack(spacing: Space.s) {
                Text(timeText(message.date))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)

                if !isUser {
                    assistantActions(message)
                }
            }
            .padding(isUser ? .trailing : .leading, indent)
        }
    }

    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            if message.role == .assistant {
                QQAvatar(kind: .assistant, size: 42)
                bubbleBody(message)
                Spacer(minLength: 44)
            } else {
                Spacer(minLength: 44)
                bubbleBody(message)
                QQAvatar(kind: .user, size: 42)
            }
        }
    }

    private func bubbleBody(_ message: ChatMessage) -> some View {
        let isUser = message.role == .user

        return VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            Text(isUser ? "我" : "鲸")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)

            Text(LinkText.attributed(message.text))
                .font(.body)
                .lineSpacing(3)
                .foregroundStyle(isUser ? Color.white : Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.s + 4)
                .padding(.vertical, Space.s + 2)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isUser ? AnyShapeStyle(Theme.userBubble) : AnyShapeStyle(Theme.assistantBubble))
                )
                .textSelection(.enabled)
        }
    }

    private func assistantActions(_ message: ChatMessage) -> some View {
        HStack(spacing: Space.m) {
            ShareLink(item: message.text) {
                Image(systemName: "square.and.arrow.up")
            }
            Button {
                UIPasteboard.general.string = message.text
            } label: {
                Image(systemName: "doc.on.doc")
            }
            Menu {
                Button {
                    speaker.speak(message.text)
                } label: {
                    Label("朗读", systemImage: "speaker.wave.2")
                }
                Button(role: .destructive) {
                    model.delete(message)
                } label: {
                    Label("删除这条", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
            }
        }
        .font(.system(size: 15))
        .foregroundStyle(Theme.tertiaryText)
        .buttonStyle(.plain)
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
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.leading, 50)
    }

    private var streamingBubble: some View {
        HStack(alignment: .top, spacing: Space.s) {
            QQAvatar(kind: .assistant, size: 42)
            TimelineView(.periodic(from: .now, by: 0.55)) { context in
                let showCaret = Int(context.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0
                Text(LinkText.attributed(model.streamingText) + AttributedString(showCaret ? "▍" : " "))
            }
                .font(.body)
                .lineSpacing(3)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.s + 4)
                .padding(.vertical, Space.s + 2)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.stroke.opacity(0.7), lineWidth: 1)
                )
            Spacer(minLength: 44)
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

    private var exportText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return model.messages.map { message in
            let who = message.role == .user ? "我" : "鲸"
            return "[\(formatter.string(from: message.date))] \(who)：\(message.text)"
        }
        .joined(separator: "\n\n")
    }

    private func dayDivider(_ date: Date) -> some View {
        Text(dayText(date))
            .font(.system(size: 12))
            .foregroundStyle(Theme.tertiaryText)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
    }

    private func dayText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    private func sourcesCard(_ sources: [ChatSource]) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("来源")
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)

            ForEach(sources) { source in
                Button {
                    reading = ReadingLink(source.url)
                } label: {
                    HStack(spacing: Space.s) {
                        Image(systemName: "link")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(source.title)
                                .font(.gmMeta.weight(.medium))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(source.url.host ?? "")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.tertiaryText)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.card)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, Space.xs)
    }

    @ViewBuilder
    private func cardView(_ card: ChatCard) -> some View {
        switch card {
        case .stock(let stock):
            StockCardView(card: stock)
        case .todo(let todo):
            TodoCardView(card: todo)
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
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, Space.s)
        .padding(.top, Space.s)
    }

    private var inputBar: some View {
        VStack(spacing: 0) {
            if let pending = model.pendingAction {
                confirmationCard(pending)
            }

            if let error = model.errorMessage {
                Text(error)
                    .font(.gmMeta)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s)
                    .padding(.top, Space.s)
            }

            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)

            HStack(alignment: .bottom, spacing: Space.s) {
                InputIconButton(systemName: "mic.fill", isEnabled: hasKey) {
                    speaker.stop()
                    showVoice = true
                }

                TextField("说点什么…", text: $input, axis: .vertical)
                    .font(.gmBody)
                    .lineLimit(1...4)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Theme.cardHigh)
                    )
                    .disabled(!hasKey)

                if model.isThinking {
                    InputIconButton(systemName: "stop.fill") {
                        stopGenerating()
                    }
                } else {
                    InputIconButton(systemName: "arrow.up", isEnabled: canSend, filled: canSend) {
                        let text = input
                        input = ""
                        send(text)
                    }
                }
            }
            .padding(.horizontal, Space.s)
            .padding(.vertical, Space.s)
        }
        .background(Theme.card)
    }

    // MARK: - 动作

    private func send(_ text: String) {
        sendTask?.cancel()
        sendTask = Task { @MainActor in
            speaker.stop()
            await model.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: settings.speakReplies,
                speaker: speaker
            )

            // 连续对话：等它把话说完，再自动开麦听下一句
            guard !Task.isCancelled,
                  settings.continuousVoice,
                  settings.speakReplies,
                  model.errorMessage == nil else { return }
            await waitForSpeechToFinish()
            guard !Task.isCancelled else { return }
            showVoice = true
        }
    }

    private func stopGenerating() {
        sendTask?.cancel()
        sendTask = nil
        speaker.stop()
    }

    private func waitForSpeechToFinish() async {
        var waited: Double = 0
        while speaker.isSpeaking && waited < 60 {
            try? await Task.sleep(nanoseconds: 300_000_000)
            waited += 0.3
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}