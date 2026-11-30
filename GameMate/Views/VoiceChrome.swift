import SwiftUI

/// 语音类弹窗共用的一套颜色和控件，保证实时通话、普通通话、语音输入看起来一致。
struct VoicePalette {
    let isDark: Bool

    init(_ scheme: ColorScheme) {
        isDark = scheme == .dark
    }

    var primary: Color { isDark ? .white : Color(red: 0.06, green: 0.09, blue: 0.16) }
    var secondary: Color { primary.opacity(0.55) }
    var faint: Color { primary.opacity(0.30) }
    var glass: Color { isDark ? .white.opacity(0.10) : .black.opacity(0.055) }
    var stroke: Color { isDark ? .white.opacity(0.14) : .black.opacity(0.08) }
    var base: Color { isDark ? .black : Color(red: 0.969, green: 0.973, blue: 0.988) }
}

/// 深色是黑底彩色光晕，浅色是冷白底淡紫淡青。
struct VoiceAuraBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = VoicePalette(scheme)
        ZStack {
            palette.base
            RadialGradient(
                colors: [
                    Color(red: 0.282, green: 0.212, blue: 0.745).opacity(palette.isDark ? 0.70 : 0.20),
                    .clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 520
            )
            RadialGradient(
                colors: [
                    Color(red: 0.043, green: 0.424, blue: 0.580).opacity(palette.isDark ? 0.65 : 0.18),
                    .clear
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 480
            )
        }
        .ignoresSafeArea()
    }
}

struct VoiceTopBar: View {
    let title: String
    let subtitle: String
    let onClose: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = VoicePalette(scheme)
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(palette.primary)
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.secondary)
            }

            Spacer()

            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.primary.opacity(0.8))
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(palette.glass))
                    .overlay(Circle().strokeBorder(palette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收起并结束")
        }
    }
}

struct VoiceCircleControl: View {
    let icon: String
    let title: String
    var size: CGFloat = 54
    var fill: Color?
    var iconColor: Color?
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = VoicePalette(scheme)
        VStack(spacing: 7) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: size > 58 ? 22 : 20, weight: .semibold))
                    .foregroundStyle(iconColor ?? palette.primary)
                    .frame(width: size, height: size)
                    .background(Circle().fill(fill ?? palette.glass))
                    .overlay(
                        Circle().strokeBorder(
                            fill == nil ? palette.stroke : .clear,
                            lineWidth: 1
                        )
                    )
            }
            .buttonStyle(.plain)

            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(palette.secondary)
        }
    }
}
