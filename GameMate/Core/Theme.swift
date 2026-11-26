import SwiftUI

enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

extension Font {
    static let gmHero = Font.system(size: 46, weight: .bold, design: .rounded)
    static let gmDisplay = Font.system(size: 30, weight: .bold, design: .rounded)
    static let gmTitle = Font.system(size: 20, weight: .semibold)
    static let gmSection = Font.system(size: 14, weight: .semibold)
    static let gmBody = Font.system(size: 14)
    static let gmMeta = Font.system(size: 12)
}

enum Theme {
    static let accent = Color(red: 0.451, green: 0.361, blue: 1.0)
    static let accentAlt = Color(red: 0.153, green: 0.804, blue: 0.863)
    static let bg = Color(red: 0.039, green: 0.047, blue: 0.071)
    static let card = Color(red: 0.078, green: 0.094, blue: 0.133)
    static let cardHigh = Color(red: 0.118, green: 0.141, blue: 0.192)
    static let stroke = Color.white.opacity(0.08)
    static let secondaryText = Color.white.opacity(0.62)
    static let tertiaryText = Color.white.opacity(0.4)

    static var gradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentAlt],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.20, green: 0.16, blue: 0.52), Color(red: 0.07, green: 0.35, blue: 0.45)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            RadialGradient(
                colors: [Theme.accent.opacity(0.30), Color.clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 420
            )
            RadialGradient(
                colors: [Theme.accentAlt.opacity(0.18), Color.clear],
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
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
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