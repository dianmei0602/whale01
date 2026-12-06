import SwiftUI

/// 实时语音通话的内容层：页签和弹窗共用，只负责展示，不负责启动/停止服务。
struct RealtimeCallScreen: View {
    let session: VoiceSessionCoordinator
    var onEnd: () -> Void
    var onFallback: (() -> Void)? = nil
    var showsStart = false
    var onStart: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @State private var undo = VoiceUndo.shared
    @State private var showCaptions = true

    private var palette: VoicePalette { VoicePalette(colorScheme) }

    var body: some View {
        GeometryReader { geometry in
            let orbSize = min(300, max(180, geometry.size.width - 72))

            ZStack {
                VoiceAuraBackground()

                VStack(spacing: 0) {
                    HStack {
                        Color.clear.frame(width: 36, height: 36)
                        Spacer(minLength: 0)
                        statusPill
                        Spacer(minLength: 0)
                        Button(action: onEnd) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.secondary)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.glass))
                                .overlay(Circle().strokeBorder(palette.stroke, lineWidth: 1))
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityLabel("关闭语音")
                    }
                    .padding(.top, 8)

                    Spacer(minLength: 18)

                    orb(size: orbSize)

                    captions

                if session.canRetryCommand {
                    retryCommandChip
                        .padding(.top, 10)
                }

                if undo.hasPending {
                    undoChip
                        .padding(.top, 8)
                }

                if isIdle {
                    startButton
                        .padding(.top, 20)
                }

                Spacer(minLength: 20)

                if case .failed(let failure) = session.state {
                    failureCard(failure.message)
                        .padding(.bottom, 12)
                }

                if !isIdle {
                    if case .ended = session.state {
                        Button("重新开始") {
                            Task { await session.restart() }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 24)
                        .background(Capsule().fill(Theme.accentFill))
                        .buttonStyle(.plain)
                        .padding(.bottom, 10)
                    }

                    controls
                }

                    Spacer().frame(height: 14)
                }
                .padding(.horizontal, 24)
                .padding(.top, 3)
            }
        }
    }

    private var isIdle: Bool {
        guard showsStart else { return false }
        return session.state == .idle || session.state == .ended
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
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 28)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.accentFillGradient))
            .shadow(color: Theme.accent.opacity(0.35), radius: 14, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("开始实时对话")
    }

    // MARK: - 光球

    private func orb(size: CGFloat) -> some View {
        VoiceOrb(
            level: session.level,
            isActive: session.isActive,
            pitch: session.pitch
        )
        .frame(width: size, height: size)
        .contentShape(Circle())
        .onTapGesture {
            if session.isSpeaking {
                session.interrupt()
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
            VStack(spacing: 8) {
                let mainCaption: String = {
                    if !session.reply.isEmpty { return "“\(session.reply)”" }
                    if !session.transcript.isEmpty { return "“\(session.transcript)”" }
                    return isIdle ? "“点击开始，直接和鲸鱼聊”" : "“我在听，直接说就行”"
                }()

                Text(mainCaption)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(palette.primary.opacity(0.95))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)

                Text(isIdle ? "火山端到端实时语音" : "实时双工语音 · 随时可打断")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: 320)
            .padding(.top, 28)
            .gmAnimation(GMMotion.standard, value: session.reply)
            .gmAnimation(GMMotion.standard, value: session.transcript)
        }
    }

    private var undoChip: some View {
        Button {
            if let message = undo.undo(todos: todos, diary: diary) {
                session.say(message)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 10, weight: .semibold))
                Text("撤销上一步")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(palette.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(palette.glass))
            .overlay(Capsule().strokeBorder(palette.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("撤销刚刚执行的操作")
    }

    private var retryCommandChip: some View {
        Button {
            session.retryCommand()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10, weight: .semibold))
                Text("没执行？交给 App 再试一次")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(palette.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(palette.glass))
            .overlay(Capsule().strokeBorder(palette.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("让 App 重新执行刚才那句")
    }

    private var statusPill: some View {
        HStack(spacing: 7) {
            if session.state == .listening, !session.isMuted {
                Circle()
                    .fill(GlassSoft.accent2)
                    .frame(width: 6, height: 6)
                    .shadow(color: GlassSoft.accent2.opacity(0.85), radius: 5)
            }

            Text(statusLine)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(statusColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Capsule().fill(palette.glass))
        .overlay(Capsule().strokeBorder(palette.stroke, lineWidth: 1))
    }

    // MARK: - 失败

    private func failureCard(_ message: String) -> some View {
        VStack(spacing: 10) {
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Theme.warning)
                .multilineTextAlignment(.center)

            HStack(spacing: 22) {
                Button("重试") {
                    Task { await session.restart() }
                }
                .foregroundStyle(palette.primary)

                if let onFallback {
                    Button("改用普通通话") {
                        onFallback()
                    }
                    .foregroundStyle(palette.secondary)
                }
            }
            .font(.system(size: 14, weight: .semibold))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.glass)
        )
    }

    // MARK: - 底部控制

    private var controls: some View {
        HStack(alignment: .center, spacing: 26) {
            VoiceCircleControl(
                icon: session.isSpeaking ? "hand.raised.fill" : (showCaptions ? "captions.bubble.fill" : "captions.bubble"),
                title: session.isSpeaking ? "打断" : "字幕"
            ) {
                if session.isSpeaking {
                    session.interrupt()
                } else {
                    GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                        showCaptions.toggle()
                    }
                }
            }

            VoiceCircleControl(
                icon: "phone.down.fill",
                title: "挂断",
                size: 66,
                fill: GlassSoft.up,
                iconColor: Theme.onBright,
                action: onEnd
            )
            .accessibilityLabel("结束通话")

            VoiceCircleControl(
                icon: session.isMuted ? "mic.slash.fill" : "mic.fill",
                title: session.isMuted ? "已静音" : "静音"
            ) {
                session.toggleMute()
            }
        }
        .padding(.top, 6)
    }

    // MARK: - 状态

    private var statusLine: String {
        if isIdle { return "准备好了就开始" }
        if session.isMuted, session.state == .listening {
            return "已静音，点麦克风恢复"
        }
        switch session.state {
        case .idle: return "准备中…"
        case .connecting: return "连接中…"
        case .listening: return "正在聆听"
        case .thinking: return "鲸鱼在想…"
        case .speaking: return "鲸鱼正在说"
        case .reconnecting: return "正在重新连接…"
        case .ended: return "通话结束"
        case .failed: return "连接失败"
        }
    }

    private var statusColor: Color {
        if case .failed = session.state { return .orange }
        return palette.primary.opacity(0.65)
    }

    private var orbLabel: String {
        switch session.state {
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
    @Environment(AssistantViewModel.self) private var assistant
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var session = VoiceSessionCoordinator()
    @State private var service = VolcanoRealtimeService()
    @State private var speaker = SpeechSpeaker()

    var onFallback: (() -> Void)? = nil

    var body: some View {
        RealtimeCallScreen(
            session: session,
            onEnd: {
                Task { @MainActor in
                    await session.hangUp()
                    dismiss()
                }
            },
            onFallback: onFallback.map { fallback in
                {
                    Task { @MainActor in
                        await session.hangUp()
                        fallback()
                    }
                }
            }
        )
        .task {
            guard session.state == .idle else { return }
            let transport = VolcanoVoiceTransport(
                service: service,
                assistant: assistant,
                settings: settings,
                todos: todos,
                diary: diary,
                speaker: speaker
            )
            await session.start(using: transport)
        }
        .onDisappear {
            Task { await session.hangUp() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                Task { @MainActor in
                    await session.hangUp()
                    dismiss()
                }
            }
        }
    }
}
