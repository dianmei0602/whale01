import SwiftUI
import UIKit

/// 全 App 统一的语音输入：打开就听，说完自动结束并交回文字
struct VoiceInputSheet: View {
    var hint: String = "说点什么"
    let onResult: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var recognizer = SpeechRecognizer()
    @State private var hasStarted = false
    @State private var delivered = false

    private var transcript: String {
        recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var needsPermission: Bool {
        guard let error = recognizer.errorMessage else { return false }
        return error.contains("权限")
    }

    private var statusText: String {
        if let error = recognizer.errorMessage { return error }
        if recognizer.isRecording {
            return transcript.isEmpty ? "在听…" : "说完会自动结束"
        }
        return transcript.isEmpty ? "没听到内容，再说一次" : "已停止"
    }

    var body: some View {
        VStack(spacing: Space.l) {
            Text(hint)
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.top, Space.l)

            VoiceOrb(level: recognizer.level, isActive: recognizer.isRecording)
                .frame(width: 216, height: 216)
                .contentShape(Circle())
                .onTapGesture { finishNow() }
                .accessibilityElement()
                .accessibilityLabel(recognizer.isRecording ? "正在听，点一下结束" : "点一下开始说话")
                .accessibilityAddTraits(.isButton)

            Text(statusText)
                .font(.gmMeta)
                .foregroundStyle(recognizer.errorMessage == nil ? Theme.secondaryText : Color.orange)
                .multilineTextAlignment(.center)

            ScrollView {
                Text(transcript.isEmpty ? "试着说一句话" : transcript)
                    .font(.gmTitle)
                    .foregroundStyle(transcript.isEmpty ? Theme.tertiaryText : Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Space.s)
                    .animation(.easeOut(duration: 0.15), value: transcript)
            }
            .frame(maxHeight: 96)
            .scrollIndicators(.hidden)

            Spacer(minLength: 0)

            bottomBar
                .padding(.bottom, Space.l)
        }
        .padding(.horizontal, Space.l)
        .background(AppBackground())
        .presentationDetents([.height(520)])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: delivered)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            await recognizer.start()
        }
        .onChange(of: recognizer.isRecording) { _, recording in
            guard hasStarted, !recording else { return }
            deliver(transcript)
        }
        .onDisappear {
            recognizer.stop()
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        HStack(spacing: Space.m) {
            Button("取消") {
                recognizer.stop()
                dismiss()
            }
            .font(.gmSection)
            .foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.m)
            .background(Capsule().fill(Theme.cardHigh))
            .buttonStyle(.plain)

            if needsPermission {
                Button("去设置开启") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.gmSection)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.m)
                .background(Capsule().fill(Theme.accent))
                .buttonStyle(.plain)
            } else if !recognizer.isRecording && transcript.isEmpty {
                Button("重说") {
                    Task { await recognizer.start() }
                }
                .font(.gmSection)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.m)
                .background(Capsule().fill(Theme.accent))
                .buttonStyle(.plain)
            } else {
                Button(recognizer.isRecording ? "说完了" : "用这段文字") {
                    finishNow()
                }
                .font(.gmSection)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.m)
                .background(Capsule().fill(Theme.accent))
                .buttonStyle(.plain)
                .disabled(transcript.isEmpty)
                .opacity(transcript.isEmpty ? 0.5 : 1)
            }
        }
    }

    /// 轻点光球或点「说完了」：立刻收尾并把文字交回去
    private func finishNow() {
        let text = transcript
        if recognizer.isRecording {
            recognizer.stop()
        }
        deliver(text)
    }

    private func deliver(_ text: String) {
        guard !delivered, !text.isEmpty else { return }
        delivered = true
        onResult(text)
        dismiss()
    }
}