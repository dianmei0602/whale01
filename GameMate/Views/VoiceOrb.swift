import SwiftUI

/// 实时语音光球：深色用星云玻璃球，浅色用亮蓝玻璃球，外层叠加流动高光与呼吸。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    private var imageName: String {
        colorScheme == .dark ? "VoiceOrbDark" : "VoiceOrbLight"
    }

    private var glow: Color {
        Color(red: 0.25, green: 0.65, blue: 1.0)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isActive)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let boost = CGFloat(isActive ? min(1, max(level, 0.06)) : 0)
            let breath = isActive ? CGFloat(sin(time * 1.6)) : 0
            let driftX = isActive ? CGFloat(sin(time * 0.7)) * 1.5 : 0
            let driftY = isActive ? CGFloat(cos(time * 0.9)) * 2 : 0
            let glintX = isActive ? 0.32 + 0.05 * CGFloat(sin(time * 0.55)) : 0.32
            let glintY = isActive ? 0.26 + 0.04 * CGFloat(cos(time * 0.45)) : 0.26

            GeometryReader { geometry in
                let side = min(geometry.size.width, geometry.size.height)

                ZStack {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: side, height: side)
                        .clipShape(Circle())

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.white.opacity(isActive ? 0.22 : 0.12), .clear],
                                center: UnitPoint(x: glintX, y: glintY),
                                startRadius: 0,
                                endRadius: side * 0.37
                            )
                        )
                        .frame(width: side, height: side)
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                }
                .frame(width: side, height: side)
                .shadow(color: glow.opacity(isActive ? 0.40 : 0.20), radius: isActive ? 30 : 20)
                .scaleEffect((isActive ? 1 + boost * 0.035 : 0.97) + breath * 0.006)
                .offset(x: driftX, y: driftY + (isActive ? -2 : 0))
                .animation(.easeOut(duration: 0.35), value: isActive)
            }
        }
    }
}