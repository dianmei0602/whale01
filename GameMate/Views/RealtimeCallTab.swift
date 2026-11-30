import SwiftUI

/// 「对话」页签：进入即开始实时语音，切走或退到后台就挂断。
struct RealtimeCallTab: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var router = AppRouter.shared
    @State private var service = VolcanoRealtimeService()
    @State private var showLegacy = false

    var body: some View {
        Group {
            if VolcanoConfig.isConfigured {
                RealtimeCallScreen(
                    service: service,
                    onEnd: { service.stop() },
                    onFallback: { showLegacy = true }
                )
            } else {
                placeholder
            }
        }
        .onAppear { startIfActive() }
        .onChange(of: router.tab) { _, tab in
            if tab == .call {
                startIfActive()
            } else {
                service.stop()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                service.stop()
            } else if phase == .active, router.tab == .call {
                startIfActive()
            }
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

    private func startIfActive() {
        guard router.tab == .call, VolcanoConfig.isConfigured else { return }
        guard !service.isActive else { return }
        Task { await service.start() }
    }
}