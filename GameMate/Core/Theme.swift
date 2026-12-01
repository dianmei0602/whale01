import SwiftUI
import UIKit

enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

extension Font {
    /// 全部走系统文本样式，跟随 iOS 设置里的「文字大小」
    static let gmDisplay = Font.system(size: 28, weight: .bold)
    static let gmTitle = Font.system(.title2).weight(.semibold)
    static let gmSection = Font.system(.headline)
    static let gmBody = Font.system(.body)
    static let gmMeta = Font.system(.footnote)
}

/// 天气、股价那种大数字：默认 52pt，跟随系统文字大小一起缩放
struct ScaledHeroText: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: .bold, design: .rounded))
    }
}

extension View {
    func scaledHeroText() -> some View {
        modifier(ScaledHeroText())
    }
}

/// 外观偏好：默认跟随系统
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// 深海鲸：墨蓝底 + 鲸蓝强调色，浅色是冷灰蓝，深色是夜色海面。
/// 全部用同一组色值派生，避免各页面自己调色。
enum Theme {
    private static func dynamic(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    /// #2E7EA8 / #4FA3D1
    static let accent = dynamic(
        UIColor(red: 0.247, green: 0.478, blue: 0.878, alpha: 1),
        UIColor(red: 0.416, green: 0.651, blue: 0.961, alpha: 1)
    )
    /// #2E9E7E / #3DBE9C
    static let accentAlt = dynamic(
        UIColor(red: 0.247, green: 0.576, blue: 0.831, alpha: 1),
        UIColor(red: 0.435, green: 0.714, blue: 0.918, alpha: 1)
    )
    /// 记事页的日记色：暖金，和待办的亮蓝拉开距离
    static let journal = dynamic(
        UIColor(red: 0.659, green: 0.467, blue: 0.251, alpha: 1),
        UIColor(red: 0.824, green: 0.651, blue: 0.443, alpha: 1)
    )
    /// 热搜/直播类暖红，不含紫色
    static let coral = dynamic(
        UIColor(red: 0.722, green: 0.361, blue: 0.290, alpha: 1),
        UIColor(red: 0.878, green: 0.541, blue: 0.471, alpha: 1)
    )
    /// AI 资讯卡：深蓝
    static let deepBlue = dynamic(
        UIColor(red: 0.184, green: 0.298, blue: 0.549, alpha: 1),
        UIColor(red: 0.498, green: 0.612, blue: 0.878, alpha: 1)
    )
    /// 榜单 / 热搜卡：石墨蓝灰
    static let slate = dynamic(
        UIColor(red: 0.353, green: 0.404, blue: 0.478, alpha: 1),
        UIColor(red: 0.647, green: 0.698, blue: 0.776, alpha: 1)
    )

    /// #EDF2F6 / #000000：深色走 iOS 经典黑
    static let bg = dynamic(
        UIColor(red: 0.902, green: 0.922, blue: 0.953, alpha: 1),
        UIColor(red: 0.043, green: 0.051, blue: 0.063, alpha: 1)
    )
    /// #FFFFFF / #1C1C1E
    static let card = dynamic(
        UIColor(red: 0.965, green: 0.976, blue: 0.996, alpha: 1),
        UIColor(red: 0.090, green: 0.102, blue: 0.125, alpha: 1)
    )
    /// #E7EDF2 / #2C2C2E
    static let cardHigh = dynamic(
        UIColor(red: 0.918, green: 0.941, blue: 0.973, alpha: 1),
        UIColor(red: 0.122, green: 0.137, blue: 0.165, alpha: 1)
    )
    static let stroke = dynamic(
        UIColor(red: 0.275, green: 0.361, blue: 0.486, alpha: 0.16),
        UIColor(red: 1, green: 1, blue: 1, alpha: 0.10)
    )

    /// 卡片正文 #0B1A24 / #FFFFFF
    static let textPrimary = dynamic(
        UIColor(red: 0.137, green: 0.192, blue: 0.275, alpha: 1),
        UIColor(red: 0.933, green: 0.945, blue: 0.969, alpha: 1)
    )
    /// 次要说明
    static let secondaryText = dynamic(
        UIColor(red: 0.137, green: 0.192, blue: 0.275, alpha: 0.58),
        UIColor(red: 0.933, green: 0.945, blue: 0.969, alpha: 0.60)
    )
    /// 时间戳之类的弱信息
    static let tertiaryText = dynamic(
        UIColor(red: 0.137, green: 0.192, blue: 0.275, alpha: 0.34),
        UIColor(red: 0.933, green: 0.945, blue: 0.969, alpha: 0.32)
    )

    /// 固定深色的彩色底上用白字，别再叠 opacity 到看不清
    static let onColorCard = Color.white

    /// 卡片用的极轻投影
    static let cardShadow = dynamic(
        UIColor(white: 0, alpha: 0.06),
        UIColor(white: 0, alpha: 0.34)
    )

    /// 聊天气泡：iOS 短信那种纯色底，不用渐变
    static let bubbleOutgoing = dynamic(
        UIColor(red: 0.247, green: 0.478, blue: 0.878, alpha: 1),
        UIColor(red: 0.247, green: 0.435, blue: 0.749, alpha: 1)
    )
    /// 和输入框同一个底色
    static let bubbleIncoming = cardHigh

    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 天气大卡：浅色走海蓝到青绿，深色才用深海蓝，跟着系统外观变
    private static let weatherTop = dynamic(
        UIColor(red: 0.118, green: 0.435, blue: 0.588, alpha: 1),
        UIColor(red: 0.043, green: 0.173, blue: 0.243, alpha: 1)
    )
    private static let weatherBottom = dynamic(
        UIColor(red: 0.122, green: 0.541, blue: 0.439, alpha: 1),
        UIColor(red: 0.078, green: 0.345, blue: 0.420, alpha: 1)
    )

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [weatherTop, weatherBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Theme.bg
            RadialGradient(
                colors: [Theme.accent.opacity(scheme == .dark ? 0.16 : 0.12), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 460
            )
            RadialGradient(
                colors: [Theme.accentAlt.opacity(scheme == .dark ? 0.12 : 0.10), .clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

struct CardStyle: ViewModifier {
    var padding: CGFloat
    var fill: Color
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(fill)
                    if let tint {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(tint.opacity(0.08))
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(tint?.opacity(0.24) ?? Theme.stroke, lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 4)
    }
}

/// 给卡片按钮一点按压反馈，滑动和点击更接近系统手感
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .brightness(configuration.isPressed ? -0.02 : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    func card(padding: CGFloat = 16, tint: Color? = nil) -> some View {
        modifier(CardStyle(padding: padding, fill: Theme.card, tint: tint))
    }

    func cardHigh(padding: CGFloat = 16) -> some View {
        modifier(CardStyle(padding: padding, fill: Theme.cardHigh))
    }
}