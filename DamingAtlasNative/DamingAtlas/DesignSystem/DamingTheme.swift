import SwiftUI

enum DamingTheme {
    static let ground = Color(red: 0.047, green: 0.043, blue: 0.035)
    static let surface = Color(red: 0.086, green: 0.078, blue: 0.067)
    static let raised = Color(red: 0.129, green: 0.114, blue: 0.094)
    static let ink = Color(red: 0.035, green: 0.031, blue: 0.027)
    static let primaryText = Color(red: 0.949, green: 0.949, blue: 0.949)
    static let secondary = Color(red: 0.694, green: 0.694, blue: 0.694)
    static let faint = Color(red: 0.541, green: 0.541, blue: 0.541)
    static let accent = Color(red: 0.439, green: 0.729, blue: 0.659)
    static let accentDeep = Color(red: 0.114, green: 0.216, blue: 0.192)
    static let paper = Color(red: 0.871, green: 0.875, blue: 0.867)
    static let frontier = accent
    static let finance = Color(red: 0.694, green: 0.694, blue: 0.694)
    static let faction = Color(red: 0.588, green: 0.557, blue: 0.494)
    static let separator = Color.white.opacity(0.09)
    static let corner: CGFloat = 16
}

struct DamingCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(DamingTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DamingTheme.corner, style: .continuous))
    }
}
