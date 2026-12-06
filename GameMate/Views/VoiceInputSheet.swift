import SwiftUI
import UIKit

/// 语音输入弹窗：和实时通话共用深色/浅色光晕样式。
struct VoiceInputSheet: View {
    var hint: String = "说点什么"
    let onResult: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var service = VolcanoRealtimeService()
    @State private var navigation = AppNavigationModel.shared
    @State private var hasStarted = false
    @State private var delivered = false

    private var palette: VoicePalette { VoicePalette(colorScheme) }

    private var transcript: String {
        let final = service.lastUtterance.trimmingCharacters(in: .whitespacesAndNewlines)
        if !final.isEmpty { return final }
        return service.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isRecording: Bool {
        switch service.phase {
        case .connecting, .listening:
            return true
        default:
            return false
        }
    }

    private var needsPermission: Bool {
        guard let error = service.errorMessage else { return false }
        return error.contains("权限")
    }

    private var needsConfiguration: Bool {
        guard let error = service.errorMessage else { return false }
        return error.contains("还没有配置火山")
    }

    private var statusText: String {
        if let error = service.errorMessage { return error }
        if service.phase == .connecting {
            return "正在连接火山语音"
        }
        if isRecording {
            return transcript.isEmpty ? "正在聆听" : "说完会自动结束"
        }
        return transcript.isEmpty ? "没听到内容，再说一次" : "已停止"
    }

    var body: some View {
        ZStack {
            VoiceAuraBackground()

            VStack(spacing: 0) {
                VoiceTopBar(title: "鲸鱼", subtitle: "火山语音输入") {
                    service.stop()
                    dismiss()
                }

                Text(hint)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)

                VoiceOrb(level: service.level, isActive: isRecording)
                    .frame(width: 156, height: 156)
                .contentShape(Circle())
                .onTapGesture { finishNow() }
                .accessibilityElement()
                .accessibilityLabel(isRecording ? "正在听，点一下结束" : "点一下开始说话")
                .accessibilityAddTraits(.isButton)
                .padding(.top, 22)

                Text(statusText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(service.errorMessage == nil ? palette.secondary : .orange)
                    .multilineTextAlignment(.center)
                    .padding(.top, 20)

                ScrollView {
                    Text(transcript.isEmpty ? "试着说一句话" : transcript)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(transcript.isEmpty ? palette.faint : palette.primary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 8)
                        .gmAnimation(GMMotion.quick, value: transcript)
                }
                .frame(maxHeight: 92)
                .scrollIndicators(.hidden)
                .padding(.top, 16)

                Spacer(minLength: 16)

                bottomBar
                    .padding(.bottom, 18)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
        }
        .presentationDetents([.height(540)])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: delivered)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            hideKeyboard()
            await service.start(mode: .dictation)
        }
        .onChange(of: service.dictationFinished) { _, finished in
            guard hasStarted, finished else { return }
            deliver(transcript)
        }
        .onDisappear {
            service.stop()
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button("取消") {
                service.stop()
                dismiss()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(palette.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Capsule().fill(palette.glass))
            .buttonStyle(.plain)

            if needsPermission {
                Button("去设置开启") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Theme.accentFill))
                .buttonStyle(.plain)
            } else if needsConfiguration {
                Button("去配置火山") {
                    service.stop()
                    navigation.send(.present(.settings))
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Theme.accentFill))
                .buttonStyle(.plain)
            } else if !isRecording && transcript.isEmpty {
                Button("重说") {
                    hasStarted = true
                    Task { await service.start(mode: .dictation) }
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Theme.accentFill))
                .buttonStyle(.plain)
            } else {
                Button(isRecording ? "说完了" : "用这段文字") {
                    finishNow()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(Theme.accentFill))
                .buttonStyle(.plain)
                .disabled(transcript.isEmpty)
                .opacity(transcript.isEmpty ? 0.5 : 1)
            }
        }
    }

    /// 轻点光球或点「说完了」：立刻收尾并把文字交回去
    private func finishNow() {
        let text = transcript
        service.stop()
        deliver(text)
    }

    private func deliver(_ text: String) {
        guard !delivered, !text.isEmpty else { return }
        delivered = true
        onResult(text)
        dismiss()
    }
}
