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
    static let gmDisplay = Font.system(.largeTitle).weight(.bold)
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
        UIColor(red: 0.180, green: 0.494, blue: 0.659, alpha: 1),
        UIColor(red: 0.310, green: 0.639, blue: 0.820, alpha: 1)
    )
    /// #2E9E7E / #3DBE9C
    static let accentAlt = dynamic(
        UIColor(red: 0.180, green: 0.620, blue: 0.494, alpha: 1),
        UIColor(red: 0.239, green: 0.745, blue: 0.612, alpha: 1)
    )

    /// #EDF2F6 / #08131C
    static let bg = dynamic(
        UIColor(red: 0.929, green: 0.949, blue: 0.965, alpha: 1),
        UIColor(red: 0.031, green: 0.075, blue: 0.110, alpha: 1)
    )
    /// #FFFFFF / #10222F
    static let card = dynamic(
        .white,
        UIColor(red: 0.063, green: 0.133, blue: 0.184, alpha: 1)
    )
    /// #E7EDF2 / #162C3B
    static let cardHigh = dynamic(
        UIColor(red: 0.906, green: 0.929, blue: 0.949, alpha: 1),
        UIColor(red: 0.086, green: 0.173, blue: 0.231, alpha: 1)
    )
    /// 助手回答的底色：#E3EBF1 / #162C3B
    static let assistantBubble = dynamic(
        UIColor(red: 0.890, green: 0.922, blue: 0.945, alpha: 1),
        UIColor(red: 0.086, green: 0.173, blue: 0.231, alpha: 1)
    )
    static let stroke = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.18),
        UIColor(red: 0.470, green: 0.630, blue: 0.730, alpha: 0.24)
    )

    /// 卡片正文 #0B1A24 / #E8F1F6
    static let textPrimary = dynamic(
        UIColor(red: 0.043, green: 0.102, blue: 0.141, alpha: 1),
        UIColor(red: 0.910, green: 0.945, blue: 0.965, alpha: 1)
    )
    /// 次要说明
    static let secondaryText = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.60),
        UIColor(red: 0.808, green: 0.886, blue: 0.933, alpha: 0.58)
    )
    /// 时间戳之类的弱信息
    static let tertiaryText = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.32),
        UIColor(red: 0.808, green: 0.886, blue: 0.933, alpha: 0.32)
    )

    /// 深色下屏幕顶部的一层微光，模拟海面反光
    static let glow = Color(red: 0.071, green: 0.196, blue: 0.275)

    /// 固定深色的彩色底上用白字，别再叠 opacity 到看不清
    static let onColorCard = Color.white

    /// 我发出去的气泡：#3E8FB8→#2A6E92 / #3F8FBC→#2A6C95
    static var userBubble: LinearGradient {
        LinearGradient(
            colors: [
                dynamic(
                    UIColor(red: 0.243, green: 0.561, blue: 0.722, alpha: 1),
                    UIColor(red: 0.247, green: 0.561, blue: 0.737, alpha: 1)
                ),
                dynamic(
                    UIColor(red: 0.165, green: 0.431, blue: 0.573, alpha: 1),
                    UIColor(red: 0.165, green: 0.424, blue: 0.584, alpha: 1)
                )
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 天气卡这类「彩色大卡」在浅色下也保持深底白字
    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.043, green: 0.173, blue: 0.243), Color(red: 0.078, green: 0.345, blue: 0.420)],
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
            if scheme == .dark {
                RadialGradient(
                    colors: [Theme.glow, Theme.glow.opacity(0)],
                    center: UnitPoint(x: 0.5, y: 0.0),
                    startRadius: 0,
                    endRadius: 520
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct CardStyle: ViewModifier {
    var padding: CGFloat
    var fill: Color

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(fill)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardStyle(padding: padding, fill: Theme.card))
    }

    func cardHigh(padding: CGFloat = 16) -> some View {
        modifier(CardStyle(padding: padding, fill: Theme.cardHigh))
    }
}