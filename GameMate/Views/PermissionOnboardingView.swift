import SwiftUI

/// 首次启动的一次性授权页：先解释用途，再弹系统授权。
struct PermissionOnboardingView: View {
    let onFinish: (Bool) -> Void

    @State private var requesting = false

    var body: some View {
        ZStack {
            AppBackground().ignoresSafeArea()

            VStack(alignment: .leading, spacing: Space.l) {
                Spacer(minLength: Space.xl)

                Image(systemName: "location.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(Theme.accent)

                Text("先让鲸鱼更懂你")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)

                Text("只请求两件事，随时可以在系统设置里关掉。")
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)

                VStack(spacing: Space.m) {
                    permissionRow(
                        icon: "location.fill",
                        title: "定位",
                        detail: "用来看你所在城市的天气；不开启也能手动选城市。"
                    )
                    permissionRow(
                        icon: "bell.badge.fill",
                        title: "通知",
                        detail: "早晚简报和待办到期提醒；只在本机排通知。"
                    )
                }
                .padding(.top, Space.s)

                Text("日历权限不会现在请求，等第一次把待办写入系统日历时再问。")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)

                Spacer(minLength: Space.l)

                Button {
                    requesting = true
                    Task { @MainActor in
                        await OnboardingPermissions.shared.requestAll()
                        // 给定位弹窗一点出现时间，再把引导页收起来
                        try? await Task.sleep(nanoseconds: 600_000_000)
                        onFinish(true)
                    }
                } label: {
                    HStack(spacing: 8) {
                        if requesting {
                            ProgressView().tint(.white)
                        }
                        Text(requesting ? "等待系统授权…" : "允许定位和通知")
                            .font(.gmSection)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(requesting)

                Button("以后再说") {
                    onFinish(false)
                }
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.bottom, Space.m)
                .disabled(requesting)
            }
            .padding(.horizontal, Space.xl)
        }
        .interactiveDismissDisabled()
    }

    private func permissionRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.accent.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.gmBody.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(detail)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }
}
