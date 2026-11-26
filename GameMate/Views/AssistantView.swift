import SwiftUI
import Combine

struct AssistantView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos

    @State private var model = AssistantViewModel()
    @State private var input = ""
    @State private var voiceMode = false
    @State private var recognizer = SpeechRecognizer()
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

                        ForEach(model.messages) { message in
                            bubble(message)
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

                        if let speechError = recognizer.errorMessage {
                            Text(speechError)
                                .font(.gmMeta)
                                .foregroundStyle(.orange)
                                .frame(maxWidth: .infinity)
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, Space.m)
                }
                .scrollIndicators(.hidden)
                .onChange(of: model.messages.count) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.isThinking) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.toolNote) { _, _ in scrollToBottom(proxy) }
                .onChange(of: model.streamingText) { _, _ in scrollToBottom(proxy) }
                .onChange(of: recognizer.isRecording) { _, recording in
                    guard !recording, voiceMode else { return }
                    let text = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    recognizer.transcript = ""
                    Task { await send(text) }
                }
            }
            .background(AppBackground())
            .safeAreaInset(edge: .bottom) { inputBar }
            .navigationTitle("助手")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("清空对话", role: .destructive) {
                            speaker.stop()
                            if recognizer.isRecording {
                                recognizer.stop()
                            }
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
        }
        .task {
            hasKey = model.hasAPIKey
            // CI 端到端测试用：带 -askAssistant 时自动问一句。
            // 用「最后一条不是同一句」判断，而不是 messages.isEmpty——
            // 对话会从磁盘恢复，用 isEmpty 会让第二次启动问不出去
            if hasKey,
               let question = AssistantViewModel.launchQuestion,
               model.messages.last?.text != question {
                await send(question)
            }
        }
        .onChange(of: showSettings) { _, presented in
            if !presented { hasKey = model.hasAPIKey }
        }
        .onReceive(NotificationCenter.default.publisher(for: .assistantKeyChanged)) { _ in
            hasKey = model.hasAPIKey
        }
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
        VStack(alignment: .leading, spacing: Space.s) {
            Text("可以这样问我")
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
            ForEach(hints, id: \.self) { hint in
                HStack(spacing: Space.s) {
                    Image(systemName: "bubble.left")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.accentAlt)
                    Text(hint)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var hints: [String] {
        [
            "今天上海天气怎么样？",
            "GitHub 上现在什么最火？",
            "微博热搜第一是什么",
            "帮我记一条待办：晚上八点打副本"
        ]
    }

    // MARK: - 消息气泡

    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            if message.role == .assistant {
                avatar(icon: "sparkles", tint: Theme.accent)
                bubbleBody(message)
                Spacer(minLength: 36)
            } else {
                Spacer(minLength: 36)
                bubbleBody(message)
                avatar(icon: "person.fill", tint: Theme.accentAlt)
            }
        }
    }

    private func bubbleBody(_ message: ChatMessage) -> some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 3) {
            Text(message.text)
                .font(.gmBody)
                .foregroundStyle(message.role == .user ? Color.white : Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(message.role == .user ? Theme.accent : Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(message.role == .user ? Color.clear : Theme.stroke, lineWidth: 1)
                )
                .textSelection(.enabled)

            Text(timeText(message.date))
                .font(.system(size: 10))
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private var streamingBubble: some View {
        HStack(alignment: .top, spacing: Space.s) {
            avatar(icon: "sparkles", tint: Theme.accent)
            Text(model.streamingText)
                .font(.gmBody)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                )
            Spacer(minLength: 36)
        }
    }

    private func avatar(icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 30, height: 30)
            .background(Circle().fill(tint.opacity(0.16)))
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

    private var inputBar: some View {
        VStack(spacing: 0) {
            if let error = model.errorMessage {
                Text(error)
                    .font(.gmMeta)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.l)
                    .padding(.top, Space.s)
            }

            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)

            HStack(alignment: .bottom, spacing: Space.s) {
                Button {
                    if recognizer.isRecording {
                        recognizer.stop()
                    }
                    voiceMode.toggle()
                    if !voiceMode { speaker.stop() }
                } label: {
                    Image(systemName: voiceMode ? "keyboard" : "mic.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(voiceMode ? Theme.accentAlt : Theme.secondaryText)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .disabled(!hasKey)

                if voiceMode {
                    Button {
                        Task {
                            if recognizer.isRecording {
                                recognizer.stop()
                            } else {
                                speaker.stop()
                                await recognizer.start()
                            }
                        }
                    } label: {
                        Text(recognizer.isRecording ? "正在听… 点一下结束" : "点一下说话")
                            .font(.gmBody.weight(.medium))
                            .foregroundStyle(recognizer.isRecording ? Color.white : Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Space.s)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(recognizer.isRecording ? Theme.accent : Theme.cardHigh)
                            )
                    }
                    .buttonStyle(.plain)
                } else {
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

                    Button {
                        let text = input
                        input = ""
                        Task { await send(text) }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(canSend ? Theme.accent : Theme.cardHigh))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
        }
        .background(Theme.card)
    }

    // MARK: - 动作

    private func send(_ text: String) async {
        speaker.stop()
        await model.send(
            text,
            settings: settings,
            todos: todos,
            speakReply: settings.speakReplies,
            speaker: speaker
        )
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