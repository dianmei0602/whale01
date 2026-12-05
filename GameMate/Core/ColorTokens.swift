import Foundation

/// 纯 sRGB 色值与对比度计算。
///
/// 放在 Core 里而不是直接写 UIColor，是为了让「主色上的文字到底够不够读」
/// 能进单元测试：色值不再只是肉眼调出来的，改 token 时测试会先报警。
struct RGBTriplet: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    private func linearChannel(_ value: Double) -> Double {
        let srgb = value / 255
        return srgb <= 0.04045
            ? srgb / 12.92
            : pow((srgb + 0.055) / 1.055, 2.4)
    }

    /// WCAG 2.x 相对亮度
    var relativeLuminance: Double {
        0.2126 * linearChannel(red)
            + 0.7152 * linearChannel(green)
            + 0.0722 * linearChannel(blue)
    }

    /// WCAG 对比度，1…21
    func contrastRatio(with other: RGBTriplet) -> Double {
        let first = relativeLuminance
        let second = other.relativeLuminance
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }
}

/// 主色「填充面 / 面上文字」的唯一真源。
///
/// 浅色主题的强调色 #3B82F6 配白字只有 3.68:1，深色主题的 #6BB6FF 配白字
/// 只有 2.15:1。所以填充面不能再直接用装饰用的 `accent`：
/// - 浅色：更深的蓝底 + 白字（5.17:1）
/// - 深色：保留亮蓝底，但改用深海墨色字（8.7:1）
/// 这样既修了对比度，也不会把浅色和深色压成同一种观感。
enum GMColorTokens {
    // 主 CTA / 选中 chip / 用户气泡的填充面
    static let accentFillLight = RGBTriplet(37, 99, 235)     // #2563EB
    static let accentFillDark = RGBTriplet(107, 182, 255)    // #6BB6FF
    static let accentFillAltLight = RGBTriplet(29, 78, 216)  // #1D4ED8
    static let accentFillAltDark = RGBTriplet(138, 224, 255) // #8AE0FF

    // 填充面上的前景（onAccent）
    static let onAccentLight = RGBTriplet(255, 255, 255)
    static let onAccentDark = RGBTriplet(11, 18, 32)         // #0B1220

    // 浅色玻璃上的强调色文字：装饰蓝做小字不够读，单独给一个更深的 ink
    static let accentTextLight = RGBTriplet(29, 78, 216)     // #1D4ED8
    static let accentTextDark = RGBTriplet(138, 224, 255)    // #8AE0FF

    /// 高亮暖色（红涨/绿跌、警示块）上的墨色字，white 在这两种颜色上只有 ~2.8:1
    static let inkOnBright = RGBTriplet(11, 18, 32)          // #0B1220

    // 测试用底色，和 GlassSoft.base 保持一致
    static let baseLight = RGBTriplet(244, 248, 255)
    static let baseDark = RGBTriplet(12, 18, 32)
}
