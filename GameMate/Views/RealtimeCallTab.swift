import SwiftUI

/// 「对话」页签：默认待机，点「开始对话」才连接；切走或退到后台就挂断。
struct RealtimeCallTab: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var router = AppRouter.shared
    @State private var service = VolcanoRealtimeService()
    @State private var showLegacy = false
    @State private var started = false

    var body: some View {
        Group {
            if VolcanoConfig.isConfigured {
                RealtimeCallScreen(
                    service: service,
                    onEnd: {
                        started = false
                        service.stop()
                    },
                    onFallback: { showLegacy = true },
                    showsStart: true,
                    onStart: {
                        guard !started else { return }
                        started = true
                        Task { await service.start() }
                    }
                )
            } else {
                placeholder
            }
        }
        .onChange(of: router.tab) { _, tab in
            if tab != .call {
                started = false
                service.stop()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // 只有真正进后台才挂断。系统权限弹窗、控制中心、通知中心都会让
            // App 进入 inactive，之前在这里挂断会打断正在执行的语音指令。
            guard phase == .background else { return }
            started = false
            service.stop()
        }
        .fullScreenCover(isPresented: $showLegacy) {
            LegacyVoiceCallView()
        }
    }

    private var placeholder: some View {
        VStack(spacing: Space.m) {
            Image(systemName: "waveform")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(Theme.accent)

            Text("实时对话还没有配置")
                .font(.gmTitle)
                .foregroundStyle(Theme.textPrimary)

            Text("在足迹页的设置里填写火山 APP ID 和 Access Token 后，就能在这里直接和鲸鱼说话。")
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.xl)

            Button("改用普通语音通话") {
                showLegacy = true
            }
            .font(.gmSection)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .background(Capsule().fill(Theme.accent))
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
    }

}