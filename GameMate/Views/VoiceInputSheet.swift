import SwiftUI

/// 统一的语音输入弹窗：打开就开始听，说完把文字交回去
struct VoiceInputSheet: View {
    var hint: String = "点下面的按钮开始说"
    let onResult: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var recognizer = SpeechRecognizer()

    private var transcript: String {
        recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: Space.l) {
            HStack {
                Text("语音输入")
                    .font(.gmTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryText)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)
            }

            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(recognizer.isRecording ? 0.22 : 0.10))
                    .frame(width: 170, height: 170)

                Image(systemName: recognizer.isRecording ? "waveform" : "mic.slash")
                    .font(.system(size: 50, weight: .semibold))
                    .foregroundStyle(recognizer.isRecording ? Theme.accent : Theme.tertiaryText)
            }
            .padding(.top, Space.s)

            Text(recognizer.isRecording ? "在听…" : "已停止")
                .font(.gmSection)
                .foregroundStyle(recognizer.isRecording ? Theme.accentAlt : Theme.secondaryText)

            ScrollView {
                Text(transcript.isEmpty ? hint : transcript)
                    .font(.gmBody)
                    .foregroundStyle(transcript.isEmpty ? Theme.tertiaryText : Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Space.s)
            }
            .frame(maxHeight: 130)

            if let error = recognizer.errorMessage {
                Text(error)
                    .font(.gmMeta)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            Button {
                Task {
                    if recognizer.isRecording {
                        recognizer.stop()
                    } else {
                        await recognizer.start()
                    }
                }
            } label: {
                Text(recognizer.isRecording ? "点一下结束" : "点一下开始")
                    .font(.gmSection)
                    .foregroundStyle(recognizer.isRecording ? Color.white : Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.m)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(recognizer.isRecording ? Theme.accent : Theme.cardHigh)
                    )
            }
            .buttonStyle(.plain)

            HStack(spacing: Space.m) {
                Button("取消") {
                    dismiss()
                }
                .font(.gmSection)
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.s)
                .background(Capsule().fill(Theme.cardHigh))
                .buttonStyle(.plain)

                Button("用这段文字") {
                    let text = transcript
                    recognizer.stop()
                    if !text.isEmpty { onResult(text) }
                    dismiss()
                }
                .font(.gmSection)
                .foregroundStyle(transcript.isEmpty ? Theme.textPrimary : Color.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.s)
                .background(Capsule().fill(transcript.isEmpty ? Theme.cardHigh : Theme.accentAlt))
                .buttonStyle(.plain)
                .disabled(transcript.isEmpty)
            }
        }
        .padding(Space.l)
        .background(AppBackground())
        .presentationDetents([.medium, .large])
        .task {
            await recognizer.start()
        }
        .onDisappear {
            recognizer.stop()
        }
    }
}