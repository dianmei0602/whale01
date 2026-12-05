import SwiftUI
import UIKit

/// 有火山实时语音凭证就走端到端实时通话，否则退回原来的识别 + DeepSeek + 朗读。
struct VoiceCallView: View {
    @State private var useLegacy = !VolcanoConfig.isConfigured

    var body: some View {
        if useLegacy {
            LegacyVoiceCallView()
        } else {
            VolcanoCallView {
                useLegacy = true
            }
        }
    }
}

/// 免提通话：听 → 发送 → 等它说完 → 接着听，循环到你挂断。
/// 说完一句话自动提交；它说话时点一下光球可以打断。
struct LegacyVoiceCallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AssistantViewModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary

    @State private var session = VoiceSessionCoordinator()
    @State private var speaker = SpeechSpeaker()
    @State private var showCaptions = true

    private var palette: VoicePalette { VoicePalette(colorScheme) }

    var body: some View {
        ZStack {
            VoiceAuraBackground()

            VStack(spacing: 0) {
                VoiceTopBar(title: "鲸鱼", subtitle: "语音通话") {
                    hangUp()
                }

                orb
                    .padding(.top, 54)

                statusView
                    .padding(.top, 26)

                captions

                if let pending = model.pendingAction {
                    pendingCard(pending)
                        .padding(.top, 12)
                }

                Spacer(minLength: 16)

                controls

                Text("轻点光球可以打断")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.faint)
                    .padding(.top, 18)
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 3)
        }
        .task {
            guard session.state == .idle else { return }
            let transport = LegacyVoiceTransport(
                recognizer: SpeechRecognizer(),
                speaker: speaker,
                model: model,
                settings: settings,
                todos: todos,
                diary: diary
            )
            await session.start(using: transport)
        }
        .onDisappear {
            Task { await session.hangUp() }
        }
    }

    // MARK: - 光球

    private var orb: some View {
        VoiceOrb(level: session.level, isActive: isListening)
            .frame(width: 190, height: 190)
            .contentShape(Circle())
            .onTapGesture(perform: tapOrb)
            .accessibilityElement()
            .accessibilityLabel(orbLabel)
            .accessibilityAddTraits(.isButton)
    }

    // MARK: - 状态与字幕

    private var statusView: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                if isListening, failure == nil {
                    Circle()
                        .fill(GlassSoft.accent2)
                        .frame(width: 6, height: 6)
                        .shadow(color: GlassSoft.accent2.opacity(0.8), radius: 5)
                }

                Text(statusLine)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(failure == nil ? palette.secondary : .orange)
                    .multilineTextAlignment(.center)
            }

            if failure != nil {
                Button("去系统设置开启麦克风") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
            }
        }
    }

    @ViewBuilder
    private var captions: some View {
        if showCaptions {
            VStack(spacing: 9) {
                if !session.transcript.isEmpty {
                    Text("你：\(session.transcript)")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !displayedReply.isEmpty {
                    Text(displayedReply)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(palette.primary.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: 340)
            .padding(.top, 26)
        }
    }

    private func pendingCard(_ pending: AssistantViewModel.PendingAction) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pending.prompt)
                .font(.system(size: 15))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.leading)

            HStack(spacing: 20) {
                Button("取消") {
                    model.confirmPendingAction(false)
                }
                .foregroundStyle(palette.secondary)

                Button("允许") {
                    model.confirmPendingAction(true)
                }
                .foregroundStyle(Theme.onAccent)
                .frame(minHeight: 44)
                .padding(.horizontal, 20)
                .background(Capsule().fill(Theme.accentFill))
            }
            .font(.system(size: 14, weight: .semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.glass)
        )
    }

    // MARK: - 控制

    private var controls: some View {
        HStack(alignment: .top, spacing: 30) {
            VoiceCircleControl(
                icon: isListening ? "waveform" : "hand.raised.fill",
                title: isListening ? "说完了" : "打断"
            ) {
                tapOrb()
            }

            VoiceCircleControl(
                icon: showCaptions ? "captions.bubble.fill" : "captions.bubble",
                title: "字幕"
            ) {
                GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                    showCaptions.toggle()
                }
            }

            VoiceCircleControl(
                icon: "phone.down.fill",
                title: "结束",
                size: 64,
                fill: GlassSoft.up,
                iconColor: Theme.onBright
            ) {
                hangUp()
            }
            .accessibilityLabel("结束通话")
        }
        .padding(.top, 6)
    }

    // MARK: - 文案

    private var isListening: Bool { session.state == .listening }

    private var failure: VoiceFailure? {
        if case .failed(let failure) = session.state {
            return failure
        }
        return nil
    }

    private var statusLine: String {
        if let failure {
            return failure.message
        }
        switch session.state {
        case .idle: return "准备中…"
        case .connecting: return "连接中…"
        case .listening: return "正在聆听"
        case .thinking: return "鲸鱼在想…"
        case .speaking: return "鲸鱼正在说"
        case .reconnecting: return "正在重新连接…"
        case .ended: return "通话结束"
        case .failed: return ""
        }
    }

    private var displayedReply: String {
        let streaming = model.streamingText.trimmingCharacters(in: .whitespacesAndNewlines)
        return streaming.isEmpty ? session.reply : streaming
    }

    private var orbLabel: String {
        switch session.state {
        case .listening: return "正在听，点一下把这句话发出去"
        case .speaking: return "它在说话，点一下打断"
        default: return "等待中"
        }
    }

    // MARK: - 逻辑

    private func tapOrb() {
        switch session.state {
        case .listening:
            session.finishListening()
        case .thinking, .speaking:
            session.interrupt()
        default:
            break
        }
    }

    private func hangUp() {
        Task {
            await session.hangUp()
            dismiss()
        }
    }
}
