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
    static let gmHero = Font.system(size: 52, weight: .bold, design: .rounded)
    static let gmDisplay = Font.system(.largeTitle).weight(.bold)
    static let gmTitle = Font.system(.title2).weight(.semibold)
    static let gmSection = Font.system(.headline)
    static let gmBody = Font.system(.body)
    static let gmMeta = Font.system(.footnote)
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

/// 全部使用系统语义色，浅色/深色随系统切换；强调色是系统蓝，不用紫。
enum Theme {
    static let accent = Color(red: 0.00, green: 0.48, blue: 1.00)
    static let accentAlt = Color(red: 0.09, green: 0.60, blue: 0.57)

    static let bg = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let cardHigh = Color(uiColor: .tertiarySystemGroupedBackground)
    /// 助手回答的底色：浅色下是中性灰，深色下比卡片再亮一点
    static let assistantBubble = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.22, alpha: 1)
            : UIColor(white: 0.95, alpha: 1)
    })
    static let stroke = Color(uiColor: .separator)

    /// 卡片正文
    static let textPrimary = Color.primary
    /// 次要说明
    static let secondaryText = Color.secondary
    /// 时间戳之类的弱信息
    static let tertiaryText = Color(uiColor: .tertiaryLabel)

    /// 固定深色的彩色底上用白字，别再叠 opacity 到看不清
    static let onColorCard = Color.white

    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentAlt], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 天气卡这类「彩色大卡」在浅色下也保持深底白字
    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.10, green: 0.29, blue: 0.54), Color(red: 0.05, green: 0.47, blue: 0.54)],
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
                colors: [Theme.accent.opacity(scheme == .dark ? 0.18 : 0.06), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 420
            )
            RadialGradient(
                colors: [Theme.accentAlt.opacity(scheme == .dark ? 0.12 : 0.04), .clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 520
            )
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