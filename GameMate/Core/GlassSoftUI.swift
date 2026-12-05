//  GlassSoftUI.swift
//  GameMate · 玻璃 + Soft UI 参考实现
//
//  定位：可直接拖进 Xcode target 的「新增文件」，全部使用新命名，
//        不会与现有 Theme / CardStyle / AppBackground / GroupCard 冲突。
//  用法：先在 Xcode 编译通过，再按 IMPLEMENTATION.md 的 Phase 1~3
//        把现有 CardStyle、AppBackground、SegmentedBar 等改成调用这里的组件。
//
//  ⚠️ 当前环境无 Swift 工具链，本文件未经过编译验证。
//     需在 Xcode 15+ / iOS 17 真机编译并逐屏目视校准。
//  ⚠️ SwiftUI 的 Material 无法复刻 CSS 的 blur(24px) saturate(180%)
//     （模糊半径与饱和度由系统固定），本实现追求的是「视觉等效」。

import SwiftUI
import UIKit

// MARK: - 01 · 设计 Token
// 对齐 design/gamemate-ui-all.html 的 :root 与 [data-theme="dark"]

enum GlassSoft {
    /// 色板变更时递增，避免极光底图继续命中旧缓存
    static let paletteVersion = "2026-12-01.1"

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }

    private static func rgb(_ token: RGBTriplet) -> UIColor {
        UIColor(
            red: CGFloat(token.red) / 255,
            green: CGFloat(token.green) / 255,
            blue: CGFloat(token.blue) / 255,
            alpha: 1
        )
    }

    /// 沿用项目现有做法：动态色跟随 window.overrideUserInterfaceStyle。
    /// 不要改成 @Environment(\.colorScheme) 拼 Color，外观切换时会闪一下。
    static func dynamic(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    // 底色与玻璃
    static let base        = dynamic(rgb(244, 248, 255), rgb(12, 18, 32))
    static let glassFill   = dynamic(rgb(255, 255, 255, 0.52), rgb(255, 255, 255, 0.07))
    static let glassStrong = dynamic(rgb(255, 255, 255, 0.74), rgb(255, 255, 255, 0.11))
    static let glassBorder = dynamic(rgb(255, 255, 255, 0.78), rgb(255, 255, 255, 0.16))
    static let hair        = dynamic(rgb(24, 43, 63, 0.10), rgb(255, 255, 255, 0.12))
    // 关键组件按 SwiftUI 的 colorScheme 显式取色，避免 UIColor 动态色在窗口
    // overrideUserInterfaceStyle 切换时解析成另一套值，出现浅色页面配深色玻璃。
    static func glassFillColor(_ scheme: ColorScheme, strong: Bool = false) -> Color {
        if scheme == .dark {
            return Color.white.opacity(strong ? 0.11 : 0.07)
        }
        return Color.white.opacity(strong ? 0.74 : 0.52)
    }

    static func glassBorderColor(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.78)
    }

    static func cardOpaqueColor(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 28 / 255, green: 34 / 255, blue: 48 / 255)
            : Color.white
    }

    static func textColor(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 234 / 255, green: 242 / 255, blue: 255 / 255)
            : Color(red: 24 / 255, green: 43 / 255, blue: 63 / 255)
    }

    static func text2Color(_ scheme: ColorScheme) -> Color {
        textColor(scheme).opacity(0.74)
    }

    /// 「降低透明度」开启后的不透明替代色
    static let cardOpaque  = dynamic(rgb(255, 255, 255), rgb(28, 34, 48))
    /// 比 cardOpaque 略高一层的不透明卡片，用于输入框/占位等
    static let cardHigh   = dynamic(rgb(248, 251, 255), rgb(36, 43, 60))

    // 彩色大卡专用底色：保持不透明，只做冷蓝/钢蓝/暖瓷的区分
    static let weatherSurfaceTop    = dynamic(rgb(238, 244, 255), rgb(24, 32, 51))
    static let weatherSurfaceBottom = dynamic(rgb(220, 232, 255), rgb(18, 24, 39))
    static let stockSurfaceTop      = dynamic(rgb(233, 238, 250), rgb(26, 32, 48))
    static let stockSurfaceBottom   = dynamic(rgb(216, 226, 242), rgb(19, 25, 38))

    // 文字：主色永远不透明，次级 74%，弱信息 50%
    static let text  = dynamic(rgb(24, 43, 63), rgb(234, 242, 255))
    static let text2 = dynamic(rgb(24, 43, 63, 0.74), rgb(234, 242, 255, 0.74))
    static let text3 = dynamic(rgb(24, 43, 63, 0.65), rgb(234, 242, 255, 0.60))

    // 语义色
    static let accent    = dynamic(rgb(59, 130, 246), rgb(107, 182, 255))
    /// 填充式主色（CTA / 选中 chip / 用户气泡）。浅色用更深的蓝保证白字 5.17:1；
    /// 深色保留亮蓝，配深海墨色字达到 8.7:1。
    static let accentFill = dynamic(
        rgb(GMColorTokens.accentFillLight),
        rgb(GMColorTokens.accentFillDark)
    )
    static let accentFillAlt = dynamic(
        rgb(GMColorTokens.accentFillAltLight),
        rgb(GMColorTokens.accentFillAltDark)
    )
    /// accentFill 上的文字/图标；永远和 accentFill 成对使用
    static let onAccent = dynamic(
        rgb(GMColorTokens.onAccentLight),
        rgb(GMColorTokens.onAccentDark)
    )
    /// 浅色玻璃上的强调色文字，比 accent 深一档
    static let accentText = dynamic(
        rgb(GMColorTokens.accentTextLight),
        rgb(GMColorTokens.accentTextDark)
    )
    /// 红涨/绿跌这类高亮块上的墨色字；两种外观都用同一个深墨色
    static let onBright = dynamic(
        rgb(GMColorTokens.inkOnBright),
        rgb(GMColorTokens.inkOnBright)
    )
    static let accent2   = dynamic(rgb(103, 199, 255), rgb(138, 224, 255))
    static let peach     = dynamic(rgb(255, 201, 176), rgb(255, 183, 155))
    static let gold      = dynamic(rgb(192, 138, 53), rgb(216, 171, 99))
    static let journal   = dynamic(rgb(168, 119, 64), rgb(210, 163, 109))
    static let coral     = dynamic(rgb(184, 92, 74), rgb(224, 138, 120))
    static let orange    = dynamic(rgb(242, 122, 58), rgb(255, 150, 92))
    /// 警告/错误提示专用，和音乐进度点的主题橙区分开
    static let warning   = dynamic(rgb(196, 118, 18), rgb(255, 186, 92))
    static let deepBlue  = dynamic(rgb(47, 76, 140), rgb(127, 156, 224))
    static let slate     = dynamic(rgb(90, 103, 122), rgb(165, 178, 198))
    static let up        = dynamic(rgb(240, 89, 90), rgb(255, 114, 114))   // 红涨
    static let down      = dynamic(rgb(42, 174, 119), rgb(67, 197, 138))   // 绿跌
    /// 数据语义色单独命名，避免和装饰色混用
    static let dataUp    = up
    static let dataDown  = down

    // 阴影：SwiftUI 用 radius + y 近似 CSS 的 blur / offset-y
    static let outerShadow  = dynamic(rgb(84, 116, 170, 0.16), rgb(0, 0, 0, 0.42))
    static let softShadow   = dynamic(rgb(84, 116, 170, 0.12), rgb(0, 0, 0, 0.35))
    static let insetShadow  = dynamic(rgb(84, 116, 170, 0.14), rgb(0, 0, 0, 0.42))
    static let topHighlight = dynamic(rgb(255, 255, 255, 0.75), rgb(255, 255, 255, 0.12))

    // 尺度：4pt 栅格
    static let rSmall: CGFloat = 12
    static let rMedium: CGFloat = 16
    static let rLarge: CGFloat = 20
    static let rCard: CGFloat = 26
    static let rSheet: CGFloat = 30
    static let rBar: CGFloat = 34
}

extension Animation {
    /// 兼容旧调用点；新代码统一用 GMMotion.spring / GMMotion.quick
    static let gmGlass: Animation = GMMotion.spring
    static let gmFast: Animation = GMMotion.quick
}

extension Font {
    /// 设计稿的大数字用 250 字重；SwiftUI 用 thin + monospacedDigit
    static func gmHero(_ size: CGFloat = 52) -> Font {
        .system(size: size, weight: .thin, design: .rounded)
    }

    /// 诗文用宋体衬线，注意要在真机上确认字体名可用
    static func gmSerif(_ size: CGFloat = 17) -> Font {
        .custom("Songti SC", size: size)
    }
}

// MARK: - 02 · 极光底
// CSS 是 4 个「椭圆」radial-gradient；SwiftUI 的 RadialGradient 只能画正圆，
// 因此用 CGContext.scaleBy 把正圆压成椭圆，一次性预渲染成底图（滚动零开销）。

enum Aurora {
    private struct Blob {
        let color: UIColor
        let center: CGPoint      // 0...1，相对宽高
        let radius: CGSize       // 0...1，相对宽高
        let fadeAt: CGFloat      // 颜色在此处衰减到透明
    }

    private static func blob(
        _ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat,
        _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ fade: CGFloat
    ) -> Blob {
        Blob(
            color: UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a),
            center: CGPoint(x: x, y: y),
            radius: CGSize(width: rx, height: ry),
            fadeAt: fade
        )
    }

    private static var cache: [String: UIImage] = [:]

    /// 背景只按这个固定尺寸渲染一次，视图尺寸变化交给 Image 缩放。
    /// 之前按 GeometryReader 的实时尺寸生成，sheet 拖动改变高度时每帧都要
    /// 重画整张位图（含 4 个径向渐变），个股弹窗上拉/下拉会明显卡顿。
    static let referenceSize = CGSize(width: 430, height: 932)

    static func image(size: CGSize, dark: Bool) -> UIImage {
        let w = max(size.width, 1), h = max(size.height, 1)
        let key = "\(Int(w))x\(Int(h))-\(dark ? "d" : "l")-\(GlassSoft.paletteVersion)"
        if let hit = cache[key] { return hit }

        let blobs: [Blob] = dark
            ? [
                blob(56, 110, 220, 0.48, 0.12, 0.08, 0.55, 0.38, 0.64),
                blob(120, 80, 220, 0.40, 0.92, 0.16, 0.45, 0.32, 0.66),
                blob(20, 120, 110, 0.34, 0.85, 0.86, 0.48, 0.36, 0.62),
                blob(180, 90, 70, 0.22, 0.08, 0.92, 0.52, 0.40, 0.66)
            ]
            : [
                blob(157, 196, 255, 0.80, 0.12, 0.08, 0.55, 0.38, 0.62),
                blob(214, 190, 255, 0.70, 0.92, 0.16, 0.45, 0.32, 0.65),
                blob(168, 240, 220, 0.66, 0.85, 0.86, 0.48, 0.36, 0.60),
                blob(255, 215, 196, 0.62, 0.08, 0.92, 0.52, 0.40, 0.65)
            ]

        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        let image = UIGraphicsImageRenderer(
            size: CGSize(width: w, height: h), format: format
        ).image { context in
            let cg = context.cgContext
            let base: UIColor = dark
                ? UIColor(red: 12 / 255, green: 18 / 255, blue: 32 / 255, alpha: 1)
                : UIColor(red: 244 / 255, green: 248 / 255, blue: 255 / 255, alpha: 1)
            base.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: w, height: h))

            for b in blobs {
                let cx = b.center.x * w, cy = b.center.y * h
                let rx = max(b.radius.width * w, 1)
                let ry = max(b.radius.height * h, 1)

                cg.saveGState()
                cg.translateBy(x: cx, y: cy)
                cg.scaleBy(x: 1, y: ry / rx)

                let colors = [
                    b.color.cgColor,
                    b.color.withAlphaComponent(0).cgColor,
                    UIColor.clear.cgColor
                ] as CFArray
                var locations: [CGFloat] = [0, b.fadeAt, 1]
                if let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: colors,
                    locations: &locations
                ) {
                    cg.drawRadialGradient(
                        gradient,
                        startCenter: .zero, startRadius: 0,
                        endCenter: .zero, endRadius: rx,
                        options: [.drawsAfterEndLocation]
                    )
                }
                cg.restoreGState()
            }
        }

        cache[key] = image
        return image
    }
}

/// 替换 AppBackground 用。用法保持 `.background(AuroraBackground())` 不变。
struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            Image(uiImage: Aurora.image(size: Aurora.referenceSize, dark: scheme == .dark))
                .resizable()
                .scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .ignoresSafeArea()
    }
}

// MARK: - 03 · 材质层

/// 内阴影近似：CSS 的 inset box-shadow 在 SwiftUI 没有原生对应。
/// 做法：给 shape 描一圈粗边 → 加外投影 → clip 回 shape 内部，
/// 只剩下「向内的暗边」。真机上按卡片大小微调 lineWidth / radius。
private struct InnerShadow<S: Shape>: ViewModifier {
    let shape: S
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat

    func body(content: Content) -> some View {
        content.overlay(
            shape.stroke(color, lineWidth: radius * 1.6)
                .shadow(color: color, radius: radius, x: x, y: y)
                .clipShape(shape)
                .allowsHitTesting(false)
        )
    }
}

private struct GlassBase<S: Shape>: View {
    let shape: S
    let reduceTransparency: Bool
    let scheme: ColorScheme

    var body: some View {
        Group {
            if reduceTransparency {
                shape.fill(GlassSoft.cardOpaqueColor(scheme))
            } else {
                shape.fill(GlassSoft.glassFillColor(scheme, strong: true))
            }
        }
    }
}

// MARK: - 04 · 三大组件 Modifier

/// 玻璃卡片：材质 + 52% 白 + 1px 白描边 + 外投影 + 顶部内高光。
/// 对应设计稿 `.card` / `.group`，是替换 CardStyle / GroupCard 的核心。
struct GlassCard: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    var corner: CGFloat = GlassSoft.rCard
    var padding: CGFloat = 18
    var tint: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return content
            .padding(padding)
            .background {
                ZStack {
                    // 阴影只挂在最底层，避免叠三层 shape 时投影过重
                    GlassBase(shape: shape, reduceTransparency: reduceTransparency, scheme: scheme)
                        .shadow(color: GlassSoft.outerShadow, radius: 24, x: 0, y: 12)
                    shape.fill(reduceTransparency ? Color.clear : GlassSoft.glassFillColor(scheme))
                    if let tint { shape.fill(tint.opacity(0.08)) }
                }
            }
            .overlay {
                let border = contrast == .increased
                    ? GlassSoft.textColor(scheme).opacity(0.35)
                    : (tint?.opacity(0.30) ?? GlassSoft.glassBorderColor(scheme))
                shape.strokeBorder(border, lineWidth: contrast == .increased ? 1.5 : 1)
            }
            .overlay {
                // inset 0 1px 0 的白色高光
                shape.strokeBorder(
                    LinearGradient(
                        colors: [GlassSoft.topHighlight, .clear],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
            }
    }
}

/// 列表行用的轻量玻璃：半透明填充 + 描边 + 轻投影，不叠 Material。
/// 长列表里重复行如果用真玻璃，会成倍增加合成层，影响滚动帧率。
struct GlassRow: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    var corner: CGFloat = 16
    var padding: CGFloat = 12
    var tint: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return content
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(reduceTransparency ? GlassSoft.cardOpaqueColor(scheme) : GlassSoft.glassFillColor(scheme, strong: true))
                    if let tint { shape.fill(tint.opacity(0.08)) }
                }
            }
            .overlay {
                let border = contrast == .increased
                    ? GlassSoft.textColor(scheme).opacity(0.35)
                    : (tint?.opacity(0.30) ?? GlassSoft.glassBorderColor(scheme))
                shape.strokeBorder(border, lineWidth: contrast == .increased ? 1.5 : 1)
            }
            .shadow(color: GlassSoft.softShadow, radius: 8, x: 0, y: 3)
    }
}

/// Soft UI 外凸控件：chip / 圆形图标按钮 / 分段控件选中块 / 主按钮
struct SoftControl<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme
    let shape: S

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    GlassBase(shape: shape, reduceTransparency: reduceTransparency, scheme: scheme)
                        .shadow(color: GlassSoft.softShadow, radius: 10, x: 0, y: 4)
                    shape.fill(reduceTransparency ? Color.clear : GlassSoft.glassFillColor(scheme, strong: true).opacity(0.55))
                }
            }
            .overlay { shape.strokeBorder(GlassSoft.glassBorderColor(scheme), lineWidth: 1) }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [GlassSoft.topHighlight, .clear],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
            }
    }
}

/// Soft UI 内凹控件：输入框 / 分段控件轨道 / 开关轨道 / 勾选圈
struct SoftInset<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme
    let shape: S

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(reduceTransparency ? GlassSoft.cardOpaqueColor(scheme) : GlassSoft.glassFillColor(scheme))
                    // 只留很轻的内凹，避免小输入框被阴影压成深灰
                    if !reduceTransparency {
                        shape.fill(Color.black.opacity(scheme == .dark ? 0.10 : 0.025))
                    }
                }
            }
            .overlay { shape.strokeBorder(GlassSoft.glassBorderColor(scheme), lineWidth: 1) }
            .modifier(
                InnerShadow(
                    shape: shape,
                    color: Color.black.opacity(scheme == .dark ? 0.22 : 0.08),
                    radius: 2.5, x: 1, y: 2
                )
            )
    }
}

/// 纯玻璃胶囊：不叠 Material，颜色更接近 HTML 的 --glass
struct GlassPill: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme
    var tint: Color? = nil

    func body(content: Content) -> some View {
        let shape = Capsule()
        return content
            .background {
                ZStack {
                    shape.fill(reduceTransparency ? GlassSoft.cardOpaqueColor(scheme) : GlassSoft.glassFillColor(scheme))
                    if let tint { shape.fill(tint.opacity(0.08)) }
                }
            }
            .overlay {
                shape.strokeBorder(tint?.opacity(0.30) ?? GlassSoft.glassBorderColor(scheme), lineWidth: 1)
            }
            .shadow(color: GlassSoft.softShadow, radius: 6, x: 0, y: 2)
    }
}

extension View {
    func glassPill(tint: Color? = nil) -> some View {
        modifier(GlassPill(tint: tint))
    }

    func glassCard(
        corner: CGFloat = GlassSoft.rCard,
        padding: CGFloat = 18,
        tint: Color? = nil
    ) -> some View {
        modifier(GlassCard(corner: corner, padding: padding, tint: tint))
    }

    func softControl<S: InsettableShape>(in shape: S) -> some View {
        modifier(SoftControl(shape: shape))
    }

    func softInset<S: InsettableShape>(in shape: S) -> some View {
        modifier(SoftInset(shape: shape))
    }

    func glassRow(
        padding: CGFloat = 12,
        corner: CGFloat = 16,
        tint: Color? = nil
    ) -> some View {
        modifier(GlassRow(corner: corner, padding: padding, tint: tint))
    }

    func softCapsule() -> some View { softControl(in: Capsule()) }
    func insetCapsule() -> some View { softInset(in: Capsule()) }
}

/*  ──────────────────────────────────────────────────────────────
    接入示例 1 · 改 Core/Theme.swift 的 CardStyle（一处改动覆盖 39 个 .card()）

        struct CardStyle: ViewModifier {
            var padding: CGFloat
            var tint: Color? = nil
            func body(content: Content) -> some View {
                content.glassCard(padding: padding, tint: tint)
            }
        }

    接入示例 2 · 改 Core/Theme.swift 的 AppBackground

        struct AppBackground: View {
            var body: some View { AuroraBackground() }
        }

    接入示例 3 · 改 Core/DesignSystem.swift 的 SegmentedBar 轨道

        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .softInset(in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        // 选中块改为：
        RoundedRectangle(cornerRadius: 11, style: .continuous)
            .softControl(in: RoundedRectangle(cornerRadius: 11, style: .continuous))

    ⚠️ 彩色大卡（天气、行情、六色资讯卡）不要整卡套玻璃：
       半透明叠在彩色渐变上会让白字对比度掉到 AA 以下。
       保留不透明渐变，只在卡内的小标签 / 按钮上用玻璃。
    ──────────────────────────────────────────────────────────────  */
