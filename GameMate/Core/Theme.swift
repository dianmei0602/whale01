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
    // Theme 只做角色别名，实际色值统一维护在 GlassSoft
    static let accent = GlassSoft.accent
    static let accentAlt = GlassSoft.accent2
    static let journal = GlassSoft.journal
    static let coral = GlassSoft.coral
    static let deepBlue = GlassSoft.deepBlue
    static let slate = GlassSoft.slate

    static let bg = GlassSoft.base
    static let card = GlassSoft.cardOpaque
    static let cardHigh = GlassSoft.cardHigh
    static let stroke = GlassSoft.hair

    static let textPrimary = GlassSoft.text
    static let secondaryText = GlassSoft.text2
    static let tertiaryText = GlassSoft.text3

    static let onColorCard = Color.white
    static let cardShadow = GlassSoft.softShadow

    static let bubbleOutgoing = GlassSoft.accent
    static let bubbleIncoming = GlassSoft.glassStrong

    static let surfaceWeatherTop = GlassSoft.weatherSurfaceTop
    static let surfaceWeatherBottom = GlassSoft.weatherSurfaceBottom
    static let surfaceStockTop = GlassSoft.stockSurfaceTop
    static let surfaceStockBottom = GlassSoft.stockSurfaceBottom
    static let surfaceMusicTop = GlassSoft.musicSurfaceTop
    static let surfaceMusicBottom = GlassSoft.musicSurfaceBottom

    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 天气大卡：深海蓝 → 亮蓝，保持彩色大卡不透明
    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [deepBlue, accent],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct AppBackground: View {
    var body: some View {
        AuroraBackground()
    }
}

struct CardStyle: ViewModifier {
    var padding: CGFloat
    var fill: Color
    var tint: Color? = nil

    func body(content: Content) -> some View {
        // fill 保留在签名里，避免 39 个调用点改动；玻璃层由 GlassCard 统一负责
        content.glassCard(padding: padding, tint: tint)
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