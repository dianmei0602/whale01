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
                .background(Circle().fill(Theme.cardHigh))
                .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                .shadow(color: Theme.cardShadow, radius: 4, x: 0, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// 输入框内的小图标按钮（发送、麦克风这类），比头部的小一号
struct InputIconButton: View {
    let systemName: String
    var isEnabled: Bool = true
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(filled ? Color.white : Theme.accent)
                .frame(width: 42, height: 42)
                .background(Circle().fill(filled ? Theme.accent : Theme.cardHigh))
                .overlay(Circle().strokeBorder(filled ? Color.clear : Theme.stroke, lineWidth: 1))
                .shadow(color: Theme.cardShadow, radius: 4, x: 0, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}