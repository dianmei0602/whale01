import SwiftUI

/// 实时语音的 Siri 式流体光球：旋转渐变底色 + 四个大色斑，边缘保持清晰。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    private let palette: [Color] = [
        Color(red: 0.38, green: 0.36, blue: 0.98),
        Color(red: 0.22, green: 0.62, blue: 0.99),
        Color(red: 0.30, green: 0.88, blue: 0.86),
        Color(red: 0.96, green: 0.43, blue: 0.76)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isActive)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let boost = CGFloat(isActive ? min(1, max(level, 0.06)) : 0)

            ZStack {
                Circle()
                    .fill(AngularGradient(colors: palette + [palette[0]], center: .center))
                    .rotationEffect(.degrees(time * 16))
                    .blur(radius: 7)
                    .scaleEffect(0.88 + boost * 0.08)

                Canvas { gc, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = min(size.width, size.height) / 2

                    for index in 0..<4 {
                        let angle = time * (0.30 + Double(index) * 0.07) + Double(index) * 2.1
                        let orbit = radius * CGFloat(0.10 + 0.06 * sin(time * 0.8 + Double(index)))
                        let x = center.x + CGFloat(cos(angle)) * orbit
                        let y = center.y + CGFloat(sin(angle * 1.27)) * orbit
                        let blob = radius * CGFloat(
                            0.56
                                + 0.06 * sin(time * 1.1 + Double(index))
                                + Double(boost) * 0.10
                        )
                        let color = palette[index % palette.count]
                        let rect = CGRect(x: x - blob, y: y - blob, width: blob * 2, height: blob * 2)

                        gc.drawLayer { layer in
                            layer.addFilter(.blur(radius: radius * 0.06))
                            layer.blendMode = .screen
                            layer.fill(
                                Path(ellipseIn: rect),
                                with: .radialGradient(
                                    Gradient(colors: [color.opacity(0.95), color.opacity(0)]),
                                    center: CGPoint(x: x, y: y),
                                    startRadius: 0,
                                    endRadius: blob
                                )
                            )
                        }
                    }
                }
                .opacity(isActive ? 1 : 0.55)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(isActive ? 0.30 : 0.18), .clear],
                            center: UnitPoint(x: 0.34, y: 0.28),
                            startRadius: 0,
                            endRadius: 66
                        )
                    )
                    .blendMode(.softLight)
                    .scaleEffect(0.92)
            }
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.42 : 0.65),
                            Color.white.opacity(0.04),
                            Color.black.opacity(colorScheme == .dark ? 0.10 : 0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
            )
            .shadow(
                color: palette[1].opacity(isActive ? (colorScheme == .dark ? 0.32 : 0.22) : 0.12),
                radius: 22
            )
            .scaleEffect(isActive ? 1 + boost * 0.04 : 0.96)
            .animation(.easeOut(duration: 0.35), value: isActive)
        }
    }
}
