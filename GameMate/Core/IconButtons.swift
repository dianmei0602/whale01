import SwiftUI

/// 页面头部的圆形图标按钮：统一 46pt 触控区、20pt 图标，四处页面长得一样
struct HeaderIconButton: View {
    let systemName: String
    var isEnabled: Bool = true
    /// 有些符号（比如 wave.3.right.circle）画稿留白多，按 20pt 会显得很小
    var iconSize: CGFloat = 20
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.tertiaryText)
                .frame(width: 46, height: 46)
                .softControl(in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressableCardStyle())
        .disabled(!isEnabled)
    }
}

/// 图标 + 文字的头部按钮。给「实时对话」这类需要明说的入口用，
/// 视觉仍是现有玻璃胶囊，不额外发明一套样式。
struct HeaderLabelButton: View {
    let title: String
    let systemName: String
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.tertiaryText)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .glassPill()
                .contentShape(Capsule())
        }
        .buttonStyle(PressableCardStyle())
        .disabled(!isEnabled)
    }
}

/// 输入框内的小图标按钮（发送、麦克风这类）。
/// 视觉仍比头部小一号，但命中区保持 44pt。
struct InputIconButton: View {
    let systemName: String
    var isEnabled: Bool = true
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(filled ? Theme.onAccent : Theme.accentText)
                .frame(width: 44, height: 44)
                .background(Circle().fill(filled ? Theme.accentFill : Color.clear))
                .softControl(in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressableCardStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}