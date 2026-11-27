import SwiftUI

/// 页面头部的圆形图标按钮：统一 46pt 触控区、20pt 图标，四处页面长得一样
struct HeaderIconButton: View {
    let systemName: String
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.tertiaryText)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Theme.cardHigh))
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
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}