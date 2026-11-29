import SwiftUI

/// 火山端到端实时语音通话：麦克风音频直接进模型，模型直接回语音。
struct VolcanoCallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var service = VolcanoRealtimeService()

    let onFallback: () -> Void

    var body: some View {
        ZStack {
            AppBackground().ignoresSafeArea()

            VStack(spacing: Space.l) {
                HStack {
                    Text("语音通话")
                        .font(.gmTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text("实时")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.accent.opacity(0.12)))
                }

                Spacer(minLength: Space.m)

                VoiceOrb(level: service.level, isActive: service.isActive)
                    .frame(width: 208, height: 208)
                    .contentShape(Circle())
                    .onTapGesture {
                        if service.isSpeaking {
                            service.interrupt()
                        }
                    }
                    .accessibilityElement()
                    .accessibilityLabel(orbLabel)
                    .accessibilityAddTraits(.isButton)

                Text(statusLine)
                    .font(.gmMeta)
                    .foregroundStyle(statusColor)
                    .multilineTextAlignment(.center)

                if case .failed(let message) = service.phase {
                    VStack(spacing: Space.s) {
                        Text(message)
                            .font(.gmBody)
                            .foregroundStyle(Color.orange)
                            .multilineTextAlignment(.center)

                        HStack(spacing: Space.m) {
                            Button("重试") {
                                Task { await service.start() }
                            }
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(Theme.accent)

                            Button("改用普通通话") {
                                onFallback()
                            }
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .padding(Space.m)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if !service.transcript.isEmpty {
                    Text("你：\(service.transcript)")
                        .font(.gmBody)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !service.replyText.isEmpty {
                    Text(service.replyText)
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

                Text("豆包实时语音 · 点光球可以打断")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .padding(.bottom, Space.l)
            }
            .padding(.horizontal, Space.l)
        }
        .task {
            await service.start()
        }
        .onDisappear {
            service.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            // 退到后台就挂断，别让麦克风和实时会话在后台一直开着
            if phase == .background {
                service.stop()
                dismiss()
            }
        }
    }

    private var statusLine: String {
        switch service.phase {
        case .idle: return "准备中…"
        case .connecting: return "连接中…"
        case .listening: return "在听，直接说"
        case .thinking: return "在回你…"
        case .speaking: return "在说，点一下光球可以打断"
        case .ended: return "通话结束"
        case .failed(_): return "连接失败"
        }
    }

    private var statusColor: Color {
        if case .failed(_) = service.phase { return .orange }
        return Theme.secondaryText
    }

    private var orbLabel: String {
        switch service.phase {
        case .listening: return "正在听"
        case .speaking: return "它在说话，点一下打断"
        default: return "等待中"
        }
    }

    private func hangUp() {
        service.stop()
        dismiss()
    }
}
