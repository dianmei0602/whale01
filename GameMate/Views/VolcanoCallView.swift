import SwiftUI

/// 实时语音通话的内容层：页签和弹窗共用，只负责展示，不负责启动/停止服务。
struct RealtimeCallScreen: View {
    let service: VolcanoRealtimeService
    var onEnd: () -> Void
    var onFallback: (() -> Void)? = nil
    var showsStart = false
    var onStart: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(AssistantViewModel.self) private var assistant
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @State private var speaker = SpeechSpeaker()
    @State private var undo = VoiceUndo.shared
    @State private var showCaptions = true

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                topBar

                orb
                    .padding(.top, 32)

                Spacer(minLength: 24)

                statusView
                    .padding(.top, 18)

                captions

                if service.canRetryCommand {
                    retryCommandChip
                        .padding(.top, 10)
                }

                if undo.hasPending {
                    undoChip
                        .padding(.top, 8)
                }

                if isIdle {
                    startButton
                        .padding(.top, 24)
                }

                if case .failed(let message) = service.phase {
                    failureCard(message)
                        .padding(.bottom, 12)
                }

                if !isIdle {
                    if case .ended = service.phase {
                        Button("重新开始") {
                            Task { await service.start() }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Theme.accent))
                        .buttonStyle(.plain)
                        .padding(.bottom, 10)
                    }

                    controls
                }

                Text(isIdle ? "点开始，然后直接说话" : "轻点光球可以打断")
                    .font(.system(size: 11))
                    .foregroundStyle(faintText)
                    .padding(.top, 18)
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 3)
        }
        .task { @MainActor in
            // 语音里的指令走本地工具链，再用火山音色把结果念出来
            service.onVoiceQuery = { text, context in
                await assistant.send(
                    text,
                    settings: settings,
                    todos: todos,
                    diary: diary,
                    speakReply: false,
                    speaker: speaker,
                    voiceCall: true,
                    autoConfirmWrites: true,
                    voiceContext: context
                )
            }
        }
    }

    private var isIdle: Bool {
        guard showsStart else { return false }
        if case .idle = service.phase { return true }
        if case .ended = service.phase { return true }
        return false
    }

    private var startButton: some View {
        Button {
            onStart?()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .semibold))
                Text("开始对话")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 28)
            .padding(.vertical, 13)
            .background(
                Capsule().fill(
                    LinearGradient(
                        colors: [Theme.accent, Theme.accentAlt],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            )
            .shadow(color: Theme.accent.opacity(0.35), radius: 14, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("开始实时对话")
    }

    // MARK: - 背景

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? .white : Color(red: 0.06, green: 0.09, blue: 0.16) }
    private var secondaryText: Color { primaryText.opacity(0.55) }
    private var faintText: Color { primaryText.opacity(0.30) }
    private var glassFill: Color { isDark ? .white.opacity(0.10) : .black.opacity(0.055) }
    private var glassStroke: Color { isDark ? .white.opacity(0.14) : .black.opacity(0.08) }

    private var background: some View {
        ZStack {
            (isDark ? Color.black : Color(red: 0.969, green: 0.973, blue: 0.988))
            RadialGradient(
                colors: [
                    Color(red: 0.282, green: 0.212, blue: 0.745).opacity(isDark ? 0.70 : 0.20),
                    .clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 520
            )
            RadialGradient(
                colors: [
                    Color(red: 0.043, green: 0.424, blue: 0.580).opacity(isDark ? 0.65 : 0.18),
                    .clear
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 480
            )
        }
        .ignoresSafeArea()
    }

    // MARK: - 顶部

    private var topBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("鲸鱼")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(primaryText)
                Text("实时对话")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(secondaryText)
            }

            Spacer()
        }
    }

    // MARK: - 光球

    private var orb: some View {
        let size = min(300, UIScreen.main.bounds.width - 72)
        return VoiceOrb(level: service.level, isActive: service.isActive, pitch: service.pitch)
            .frame(width: size, height: size)
        .contentShape(Circle())
        .onTapGesture {
            if service.isSpeaking {
                service.interrupt()
            }
        }
        .accessibilityElement()
        .accessibilityLabel(orbLabel)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - 字幕

    @ViewBuilder
    private var captions: some View {
        if showCaptions {
            VStack(spacing: 9) {
                if !service.transcript.isEmpty {
                    Text("你：\(service.transcript)")
                        .font(.system(size: 13))
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !service.replyText.isEmpty {
                    Text(service.replyText)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(primaryText.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: 340)
            .padding(.top, 26)
            .animation(.easeOut(duration: 0.2), value: service.replyText)
        }
    }

    private var undoChip: some View {
        Button {
            if let message = undo.undo(todos: todos, diary: diary) {
                service.say(message)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 10, weight: .semibold))
                Text("撤销上一步")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(secondaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(glassFill))
            .overlay(Capsule().strokeBorder(glassStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("撤销刚刚执行的操作")
    }

    private var retryCommandChip: some View {
        Button {
            service.retryLastAsCommand()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10, weight: .semibold))
                Text("没执行？交给 App 再试一次")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(secondaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(glassFill))
            .overlay(Capsule().strokeBorder(glassStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("让 App 重新执行刚才那句")
    }

    private var statusView: some View {
        HStack(spacing: 8) {
            if case .listening = service.phase, !service.isMuted {
                Circle()
                    .fill(Color(red: 0.37, green: 0.90, blue: 0.78))
                    .frame(width: 6, height: 6)
                    .shadow(color: Color(red: 0.37, green: 0.90, blue: 0.78).opacity(0.8), radius: 5)
            }

            Text(statusLine)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(statusColor)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - 失败

    private func failureCard(_ message: String) -> some View {
        VStack(spacing: 10) {
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)

            HStack(spacing: 22) {
                Button("重试") {
                    Task { await service.start() }
                }
                .foregroundStyle(primaryText)

                if let onFallback {
                    Button("改用普通通话") {
                        onFallback()
                    }
                    .foregroundStyle(secondaryText)
                }
            }
            .font(.system(size: 14, weight: .semibold))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(glassFill)
        )
    }

    // MARK: - 底部控制

    private var controls: some View {
        HStack(alignment: .top, spacing: 30) {
            circleControl(
                icon: service.isMuted ? "waveform.slash" : "waveform",
                title: service.isMuted ? "已静音" : "静音"
            ) {
                service.toggleMute()
            }

            circleControl(
                icon: showCaptions ? "captions.bubble.fill" : "captions.bubble",
                title: "字幕"
            ) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showCaptions.toggle()
                }
            }

            VStack(spacing: 7) {
                Button(action: onEnd) {
                    Image(systemName: "waveform.slash")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Color(red: 0.85, green: 0.22, blue: 0.20)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("结束通话")

                Text("结束")
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryText)
            }
        }
        .padding(.top, 6)
    }

    private func circleControl(
        icon: String,
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 7) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(glassFill))
                    .overlay(
                        Circle().strokeBorder(glassStroke, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(secondaryText)
        }
    }

    // MARK: - 状态

    private var statusLine: String {
        if isIdle { return "准备好了就开始" }
        if service.isMuted, case .listening = service.phase {
            return "已静音，点麦克风恢复"
        }
        switch service.phase {
        case .idle: return "准备中…"
        case .connecting: return "连接中…"
        case .listening: return "正在聆听"
        case .thinking: return "鲸鱼在想…"
        case .speaking: return "鲸鱼正在说"
        case .ended: return "通话结束"
        case .failed(_): return "连接失败"
        }
    }

    private var statusColor: Color {
        if case .failed(_) = service.phase { return .orange }
        return primaryText.opacity(0.65)
    }

    private var orbLabel: String {
        switch service.phase {
        case .listening: return "正在听"
        case .speaking: return "鲸鱼在说话，点一下打断"
        default: return "等待中"
        }
    }
}

/// 弹窗形态的实时通话：进入即连接，退出即挂断。
struct VolcanoCallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var service = VolcanoRealtimeService()

    let onFallback: () -> Void

    var body: some View {
        RealtimeCallScreen(
            service: service,
            onEnd: {
                service.stop()
                dismiss()
            },
            onFallback: onFallback
        )
        .task {
            await service.start()
        }
        .onDisappear {
            service.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                service.stop()
                dismiss()
            }
        }
    }
}