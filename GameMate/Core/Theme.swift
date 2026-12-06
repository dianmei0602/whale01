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

/// 全局动效 token。页面里不要再写裸的 `.easeOut(duration: 0.2)` / `.snappy`：
/// 统一从这里取，Reduce Motion 也只需要在这一层判断。
enum GMMotion {
    /// 按压反馈：轻快弹簧回弹，统一所有卡片与按钮手感
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.74)
    /// 小范围状态切换
    static let quick = Animation.easeOut(duration: 0.15)
    /// 常规界面变化
    static let standard = Animation.easeOut(duration: 0.2)
    /// 列表/胶囊选中
    static let snappy = Animation.snappy(duration: 0.28)
    /// 卡片出现、撤销条
    static let spring = Animation.spring(response: 0.32, dampingFraction: 0.86)
    /// 流式文本增长时的滚动，保持无动画节奏
    static let stream = Animation.linear(duration: 0.12)

    /// 系统开启「减弱动态效果」时，动画一律返回 nil，而不是换一个更弱的动画
    static func effective(_ animation: Animation?, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }

    /// 大位移 + 淡入；Reduce Motion 下退化成纯淡入，保留状态反馈
    static func transition(reduceMotion: Bool, edge: Edge = .bottom) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    /// 把 `withAnimation` 收口，避免每个调用点自己判断 Reduce Motion
    static func run(_ animation: Animation? = GMMotion.standard,
                    reduceMotion: Bool,
                    _ body: () -> Void) {
        withAnimation(effective(animation, reduceMotion: reduceMotion), body)
    }
}

extension View {
    /// 带 Reduce Motion 判断的 `.animation(_:value:)`
    func gmAnimation<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(GMAnimationModifier(animation: animation, value: value))
    }
}

private struct GMAnimationModifier<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let animation: Animation
    let value: Value

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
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
    static let orange = GlassSoft.orange
    static let warning = GlassSoft.warning
    static let deepBlue = GlassSoft.deepBlue
    static let slate = GlassSoft.slate

    static let bg = GlassSoft.base
    static let card = GlassSoft.cardOpaque
    static let cardHigh = GlassSoft.cardHigh
    static let stroke = GlassSoft.hair

    static let textPrimary = GlassSoft.text
    static let secondaryText = GlassSoft.text2
    static let tertiaryText = GlassSoft.text3

    /// 主色填充面（CTA、选中 chip、用户气泡）专用。
    /// 不要再用 `accent` 当填充面；`accent` 只负责装饰线和图标。
    static let accentFill = GlassSoft.accentFill
    static let accentFillAlt = GlassSoft.accentFillAlt
    /// 填充面上的文字/图标；和 accentFill 成对使用
    static let onAccent = GlassSoft.onAccent
    /// 浅色玻璃上的强调色文字；比 accent 更深，小字才够读
    static let accentText = GlassSoft.accentText
    /// 红涨/绿跌等高亮色块上的墨色文字
    static let onBright = GlassSoft.onBright

    static let onColorCard = GlassSoft.onAccent
    static let cardShadow = GlassSoft.softShadow

    static let bubbleOutgoing = GlassSoft.accentFill
    static let bubbleIncoming = GlassSoft.glassStrong

    static let surfaceWeatherTop = GlassSoft.weatherSurfaceTop
    static let surfaceWeatherBottom = GlassSoft.weatherSurfaceBottom
    static let surfaceStockTop = GlassSoft.stockSurfaceTop
    static let surfaceStockBottom = GlassSoft.stockSurfaceBottom

    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 选中 chip / 主按钮的填充渐变：两端都满足 onAccent 的 4.5:1
    static var accentFillGradient: LinearGradient {
        LinearGradient(
            colors: [accentFillAlt, accentFill],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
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

/// 给卡片按钮一点按压反馈，滑动和点击更接近系统手感。
/// Reduce Motion 下保留亮度反馈、去掉缩放。
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableCardBody(configuration: configuration)
    }

    private struct PressableCardBody: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        let configuration: ButtonStyleConfiguration

        var body: some View {
            configuration.label
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.975 : 1))
                .brightness(configuration.isPressed ? -0.02 : 0)
                .animation(
                    reduceMotion ? nil : GMMotion.press,
                    value: configuration.isPressed
                )
        }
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