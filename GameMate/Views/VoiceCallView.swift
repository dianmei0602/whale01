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

    @State private var recognizer = SpeechRecognizer()
    @State private var speaker = SpeechSpeaker()
    @State private var phase: Phase = .listening
    @State private var lastUser = ""
    @State private var lastReply = ""
    @State private var loop: Task<Void, Never>?
    @State private var showCaptions = true

    private enum Phase: Equatable {
        case listening, thinking, speaking, ended
    }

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
            // 通话期间别让屏幕自己睡过去，否则麦克风会被系统收走
            UIApplication.shared.isIdleTimerDisabled = true
            // 通话里停顿 1.4 秒就收尾，比文字语音输入的 2.5 秒更跟手
            recognizer.silenceInterval = 1.4
            await startListening()
        }
        .onChange(of: speaker.isSpeaking) { _, speaking in
            if speaking, phase == .thinking {
                phase = .speaking
            }
        }
        .onChange(of: recognizer.isRecording) { _, recording in
            guard !recording, phase == .listening else { return }
            let text = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                if recognizer.errorMessage == nil {
                    Task {
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        if phase == .listening { await startListening() }
                    }
                }
            } else {
                lastUser = text
                send(text)
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            loop?.cancel()
            speaker.stop()
            recognizer.stop()
        }
    }

    // MARK: - 光球

    private var orb: some View {
        VoiceOrb(level: recognizer.level, isActive: recognizer.isRecording)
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
                if phase == .listening, recognizer.errorMessage == nil {
                    Circle()
                        .fill(GlassSoft.accent2)
                        .frame(width: 6, height: 6)
                        .shadow(color: GlassSoft.accent2.opacity(0.8), radius: 5)
                }

                Text(statusLine)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(recognizer.errorMessage == nil ? palette.secondary : .orange)
                    .multilineTextAlignment(.center)
            }

            if recognizer.errorMessage != nil {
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
                if !lastUser.isEmpty {
                    Text("你：\(lastUser)")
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
                icon: phase == .listening ? "waveform" : "waveform.slash",
                title: phase == .listening ? "说完了" : "打断"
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
                icon: "waveform.slash",
                title: "结束",
                size: 64,
                fill: GlassSoft.up,
                iconColor: Theme.onBright
            ) {
                hangUp()
            }
        }
        .padding(.top, 6)
    }

    // MARK: - 文案

    private var statusLine: String {
        if let error = recognizer.errorMessage, phase == .listening {
            return error
        }
        switch phase {
        case .listening: return "正在聆听"
        case .thinking: return "鲸鱼在想…"
        case .speaking: return "鲸鱼正在说"
        case .ended: return "通话结束"
        }
    }

    private var displayedReply: String {
        let streaming = model.streamingText.trimmingCharacters(in: .whitespacesAndNewlines)
        return streaming.isEmpty ? lastReply : streaming
    }

    private var orbLabel: String {
        switch phase {
        case .listening: return "正在听，点一下把这句话发出去"
        case .speaking: return "它在说话，点一下打断"
        default: return "等待中"
        }
    }

    // MARK: - 逻辑

    private func tapOrb() {
        switch phase {
        case .listening:
            recognizer.stop()
        case .speaking:
            loop?.cancel()
            speaker.stop()
            Task { await startListening() }
        case .thinking:
            loop?.cancel()
            speaker.stop()
            Task { await startListening() }
        case .ended:
            break
        }
    }

    private func startListening() async {
        guard phase != .ended else { return }
        phase = .listening
        await recognizer.start()
    }

    private func send(_ text: String) {
        phase = .thinking
        loop?.cancel()
        loop = Task { @MainActor in
            let reply = await model.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: true,
                speaker: speaker,
                voiceCall: true,
                autoConfirmWrites: true
            )
            guard !Task.isCancelled else { return }

            lastReply = reply ?? model.messages.last?.text ?? ""
            phase = .speaking
            await waitForSpeech()
            guard !Task.isCancelled else { return }
            await startListening()
        }
    }

    private func waitForSpeech() async {
        var waited: Double = 0
        while speaker.isSpeaking && waited < 60 {
            try? await Task.sleep(nanoseconds: 300_000_000)
            waited += 0.3
        }
    }

    private func hangUp() {
        UIApplication.shared.isIdleTimerDisabled = false
        phase = .ended
        loop?.cancel()
        speaker.stop()
        recognizer.stop()
        dismiss()
    }
}
