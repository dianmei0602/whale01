import SwiftUI

struct AssistantKeyPrompt: View {
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: Space.m) {
            Image(systemName: "key.horizontal.fill")
                .font(.system(size: 26))
                .foregroundStyle(Theme.tertiaryText)
            Text("还没有配置 DeepSeek API Key")
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
            Text("填好 Key 就能直接问我天气、榜单、资讯，还能让我帮你记待办")
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button("去设置里填写", action: onOpenSettings)
                .font(.gmSection)
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Space.l)
                .frame(minHeight: 44)
                .background(Capsule().fill(Theme.accentFill))
                .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
        .card()
    }
}

struct AssistantEmptyState: View {
    let hasKey: Bool
    let suggestions: [String]
    let onVoiceTap: () -> Void
    let onStartCall: () -> Void
    let onSelectSuggestion: (String) -> Void

    var body: some View {
        VStack(spacing: Space.l) {
            Button(action: onVoiceTap) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.12))
                        .frame(width: 104, height: 104)
                    Circle()
                        .strokeBorder(Theme.accent.opacity(0.25), lineWidth: 1)
                        .frame(width: 124, height: 124)
                    Image(systemName: "waveform")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .buttonStyle(.plain)
            .disabled(!hasKey)
            .accessibilityLabel("点一下说话")

            VStack(spacing: 4) {
                Text(hasKey ? "点一下说话" : "先在设置里填 DeepSeek Key")
                    .font(.gmTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(hasKey ? "也可以直接在下面打字" : "填好之后就能开口问了")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
            }

            // 空态就给一个写明的实时对话入口，不要求用户先猜「长按波形」
            Button(action: onStartCall) {
                Label("实时对话", systemImage: "phone.fill")
                    .font(.gmSection)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, Space.l)
                    .frame(minHeight: 44)
                    .glassPill(tint: Theme.accent)
                    .contentShape(Capsule())
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityHint("不用打字，直接和鲸鱼说话")

            VStack(spacing: Space.s) {
                ForEach(suggestions, id: \.self) { hint in
                    Button {
                        onSelectSuggestion(hint)
                    } label: {
                        HStack(spacing: Space.s) {
                            Image(systemName: "bubble.left")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.accent)
                            Text(hint)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Space.m)
                        .padding(.vertical, Space.s + 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            Color.clear
                                .softControl(
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, Space.s)
        }
        .padding(.top, Space.xl)
        .frame(maxWidth: .infinity)
    }
}
