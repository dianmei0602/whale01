import SwiftUI

/// 火山端到端实时语音通话：参考 Gemini Live 的沉浸式布局。
struct VolcanoCallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var service = VolcanoRealtimeService()
    @State private var showCaptions = true

    let onFallback: () -> Void

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                topBar

                Spacer(minLength: 20)

                orb

                Text(statusLine)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(statusColor)
                    .multilineTextAlignment(.center)
                    .padding(.top, 22)

                captions

                Spacer(minLength: 20)

                if case .failed(let message) = service.phase {
                    failureCard(message)
                        .padding(.bottom, 12)
                }

                controls

                Text("轻点光球可以打断")
                    .font(.system(size: 11))
                    .foregroundStyle(faintText)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
        }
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

    // MARK: - 背景

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? .white : Color(red: 0.06, green: 0.09, blue: 0.16) }
    private var secondaryText: Color { primaryText.opacity(0.62) }
    private var faintText: Color { primaryText.opacity(0.30) }
    private var glassFill: Color { isDark ? .white.opacity(0.10) : .black.opacity(0.055) }
    private var glassStroke: Color { isDark ? .white.opacity(0.14) : .black.opacity(0.08) }

    private var background: some View {
        ZStack {
            (isDark ? Color.black : Color(red: 0.955, green: 0.960, blue: 0.980))
            RadialGradient(
                colors: [
                    Color(red: 0.20, green: 0.16, blue: 0.55).opacity(isDark ? 0.75 : 0.22),
                    .clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 520
            )
            RadialGradient(
                colors: [
                    Color(red: 0.04, green: 0.30, blue: 0.42).opacity(isDark ? 0.70 : 0.18),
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
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(primaryText)
                Text("实时对话")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(secondaryText)
            }

            Spacer()

            Button {
                hangUp()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(primaryText.opacity(0.8))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(glassFill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收起并结束")
        }
    }

    // MARK: - 光球

    private var orb: some View {
        ZStack {
            Circle()
                .strokeBorder(isDark ? .white.opacity(0.10) : .black.opacity(0.08), lineWidth: 1)
                .frame(width: 218, height: 218)

            VoiceOrb(level: service.level, isActive: service.isActive)
                .frame(width: 190, height: 190)
        }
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
            VStack(spacing: 8) {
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
            .padding(.top, 18)
            .animation(.easeOut(duration: 0.2), value: service.replyText)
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

                Button("改用普通通话") {
                    onFallback()
                }
                .foregroundStyle(secondaryText)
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
                icon: service.isMuted ? "mic.slash.fill" : "mic.fill",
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
                Button {
                    hangUp()
                } label: {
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
                    .foregroundStyle(.white.opacity(0.5))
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
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    // MARK: - 状态

    private var statusLine: String {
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

    private func hangUp() {
        service.stop()
        dismiss()
    }
}
