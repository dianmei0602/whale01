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

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                topBar

                orb
                    .padding(.top, 24)

                statusView
                    .padding(.top, 16)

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

                Text(isIdle ? "点开始，然后直接说话" : "轻点光球可以打断")
                    .font(.system(size: 11))
                    .foregroundStyle(faintText)
                    .padding(.top, 18)
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 3)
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

    // MARK: - 背景

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { GlassSoft.text }
    private var secondaryText: Color { primaryText.opacity(0.55) }
    private var faintText: Color { primaryText.opacity(0.30) }
    private var glassFill: Color { isDark ? .white.opacity(0.10) : .black.opacity(0.055) }
    private var glassStroke: Color { isDark ? .white.opacity(0.14) : .black.opacity(0.08) }

    private var background: some View {
        ZStack {
            GlassSoft.base
            RadialGradient(
                colors: [
                    GlassSoft.deepBlue.opacity(isDark ? 0.70 : 0.20),
                    .clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 520
            )
            RadialGradient(
                colors: [
                    GlassSoft.accent2.opacity(isDark ? 0.65 : 0.18),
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
        return VoiceOrb(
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
            VStack(spacing: 9) {
                if !session.transcript.isEmpty {
                    Text("你：\(session.transcript)")
                        .font(.system(size: 13))
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !session.reply.isEmpty {
                    Text(session.reply)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(primaryText.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: 340)
            .padding(.top, 26)
            .gmAnimation(GMMotion.standard, value: session.reply)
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
            session.retryCommand()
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
            if session.state == .listening, !session.isMuted {
                Circle()
                    .fill(GlassSoft.accent2)
                    .frame(width: 6, height: 6)
                    .shadow(color: GlassSoft.accent2.opacity(0.8), radius: 5)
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
                .foregroundStyle(Theme.warning)
                .multilineTextAlignment(.center)

            HStack(spacing: 22) {
                Button("重试") {
                    Task { await session.restart() }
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
                icon: session.isMuted ? "waveform.slash" : "waveform",
                title: session.isMuted ? "已静音" : "静音"
            ) {
                session.toggleMute()
            }

            circleControl(
                icon: showCaptions ? "captions.bubble.fill" : "captions.bubble",
                title: "字幕"
            ) {
                GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                    showCaptions.toggle()
                }
            }

            VStack(spacing: 7) {
                Button(action: onEnd) {
                    Image(systemName: "waveform.slash")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.onBright)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(GlassSoft.up))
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
        return primaryText.opacity(0.65)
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

    let onFallback: () -> Void

    var body: some View {
        RealtimeCallScreen(
            session: session,
            onEnd: {
                Task { @MainActor in
                    await session.hangUp()
                    dismiss()
                }
            },
            onFallback: {
                Task { @MainActor in
                    await session.hangUp()
                    onFallback()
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
