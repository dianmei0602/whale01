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

    private enum Phase: Equatable {
        case listening, thinking, speaking, ended
    }

    var body: some View {
        ZStack {
            AppBackground().ignoresSafeArea()

            VStack(spacing: Space.l) {
                HStack {
                    Text("语音通话")
                        .font(.gmTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text("免提中")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.cardHigh))
                }

                Spacer(minLength: Space.m)

                VoiceOrb(level: recognizer.level, isActive: recognizer.isRecording)
                    .frame(width: 208, height: 208)
                    .contentShape(Circle())
                    .onTapGesture(perform: tapOrb)
                    .accessibilityElement()
                    .accessibilityLabel(orbLabel)
                    .accessibilityAddTraits(.isButton)

                Text(statusLine)
                    .font(.gmMeta)
                    .foregroundStyle(recognizer.errorMessage == nil ? Theme.secondaryText : Color.orange)
                    .multilineTextAlignment(.center)

                if recognizer.errorMessage != nil {
                    Button("去设置开启麦克风") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.gmBody.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }

                // 写操作需要确认：通话页自己也给按钮，别让这一轮卡在看不见的聊天页
                if let pending = model.pendingAction {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text(pending.prompt)
                            .font(.gmBody)
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: Space.m) {
                            Button("取消") {
                                model.confirmPendingAction(false)
                            }
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)

                            Button("允许") {
                                model.confirmPendingAction(true)
                            }
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, Space.l)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Theme.accent))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Space.m)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if !lastUser.isEmpty {
                    Text("你：\(lastUser)")
                        .font(.gmBody)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !displayedReply.isEmpty {
                    Text(displayedReply)
                        .font(.gmBody)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .padding(.horizontal, Space.s)
                }

                Spacer(minLength: Space.m)

                Button {
                    hangUp()
                } label: {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Color(red: 0.80, green: 0.24, blue: 0.22)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("挂断")

                Text("点一下光球可以打断它、马上接着说")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .padding(.bottom, Space.l)
            }
            .padding(.horizontal, Space.l)
        }
        .task {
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
            loop?.cancel()
            speaker.stop()
            recognizer.stop()
        }
    }

    private var statusLine: String {
        if let error = recognizer.errorMessage, phase == .listening {
            return error
        }
        switch phase {
        case .listening: return "在听，直接说"
        case .thinking: return "在回你…"
        case .speaking: return "在说，点一下光球可以打断"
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
            await model.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: true,
                speaker: speaker,
                voiceCall: true
            )
            guard !Task.isCancelled else { return }

            lastReply = model.messages.last?.text ?? ""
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
        phase = .ended
        loop?.cancel()
        speaker.stop()
        recognizer.stop()
        dismiss()
    }
}
