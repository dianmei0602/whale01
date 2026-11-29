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
    /// 记事页的日记色：暖金，和待办的鲸蓝拉开距离
    static let journal = dynamic(
        UIColor(red: 0.722, green: 0.478, blue: 0.161, alpha: 1),
        UIColor(red: 0.859, green: 0.639, blue: 0.318, alpha: 1)
    )

    /// #EDF2F6 / #000000：深色走 iOS 经典黑
    static let bg = dynamic(
        UIColor(red: 0.929, green: 0.949, blue: 0.965, alpha: 1),
        UIColor(red: 0, green: 0, blue: 0, alpha: 1)
    )
    /// #FFFFFF / #1C1C1E
    static let card = dynamic(
        .white,
        UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
    )
    /// #E7EDF2 / #2C2C2E
    static let cardHigh = dynamic(
        UIColor(red: 0.906, green: 0.929, blue: 0.949, alpha: 1),
        UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1)
    )
    static let stroke = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.18),
        UIColor(red: 1, green: 1, blue: 1, alpha: 0.14)
    )

    /// 卡片正文 #0B1A24 / #FFFFFF
    static let textPrimary = dynamic(
        UIColor(red: 0.043, green: 0.102, blue: 0.141, alpha: 1),
        UIColor(red: 1, green: 1, blue: 1, alpha: 1)
    )
    /// 次要说明
    static let secondaryText = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.60),
        UIColor(red: 0.922, green: 0.922, blue: 0.961, alpha: 0.60)
    )
    /// 时间戳之类的弱信息
    static let tertiaryText = dynamic(
        UIColor(red: 0.090, green: 0.176, blue: 0.235, alpha: 0.32),
        UIColor(red: 0.922, green: 0.922, blue: 0.961, alpha: 0.30)
    )

    /// 固定深色的彩色底上用白字，别再叠 opacity 到看不清
    static let onColorCard = Color.white

    /// 聊天气泡：iOS 短信那种纯色底，不用渐变
    static let bubbleOutgoing = dynamic(
        UIColor(red: 0.180, green: 0.494, blue: 0.659, alpha: 1),
        UIColor(red: 0.129, green: 0.435, blue: 0.627, alpha: 1)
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
    var body: some View {
        Theme.bg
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