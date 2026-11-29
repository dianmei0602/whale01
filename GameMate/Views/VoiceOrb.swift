import SwiftUI

/// 实时语音的 Siri 式流体光球：底层旋转渐变 + 多个加色混合的模糊光斑。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    private let palette: [Color] = [
        Color(red: 0.38, green: 0.36, blue: 0.98),
        Color(red: 0.22, green: 0.62, blue: 0.99),
        Color(red: 0.30, green: 0.88, blue: 0.86),
        Color(red: 0.96, green: 0.43, blue: 0.76),
        Color(red: 0.62, green: 0.45, blue: 1.0)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isActive)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let boost = CGFloat(isActive ? min(1, max(level, 0.06)) : 0)

            ZStack {
                Circle()
                    .fill(AngularGradient(colors: palette + [palette[0]], center: .center))
                    .rotationEffect(.degrees(time * 16))
                    .blur(radius: 12)
                    .scaleEffect(0.84 + boost * 0.10)

                Canvas { gc, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = min(size.width, size.height) / 2

                    for index in 0..<5 {
                        let angle = time * (0.32 + Double(index) * 0.06) + Double(index) * 1.9
                        let orbit = radius * CGFloat(0.12 + 0.07 * sin(time * 0.8 + Double(index)))
                        let x = center.x + CGFloat(cos(angle)) * orbit
                        let y = center.y + CGFloat(sin(angle * 1.27)) * orbit
                        let blob = radius * CGFloat(
                            0.38
                                + 0.10 * sin(time * 1.1 + Double(index))
                                + Double(boost) * 0.20
                        )
                        let color = palette[index % palette.count]
                        let rect = CGRect(x: x - blob, y: y - blob, width: blob * 2, height: blob * 2)

                        gc.drawLayer { layer in
                            layer.addFilter(.blur(radius: radius * 0.09))
                            layer.blendMode = .plusLighter
                            layer.fill(
                                Path(ellipseIn: rect),
                                with: .radialGradient(
                                    Gradient(colors: [color.opacity(0.9), color.opacity(0)]),
                                    center: CGPoint(x: x, y: y),
                                    startRadius: 0,
                                    endRadius: blob
                                )
                            )
                        }
                    }
                }
                .blendMode(.plusLighter)
                .opacity(isActive ? 1 : 0.5)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(isActive ? 0.55 : 0.25), .clear],
                            center: UnitPoint(x: 0.34, y: 0.28),
                            startRadius: 0,
                            endRadius: 90
                        )
                    )
                    .blendMode(.softLight)
                    .scaleEffect(0.9)
            }
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.08),
                    lineWidth: 1
                )
            )
            .shadow(
                color: palette[1].opacity(isActive ? (colorScheme == .dark ? 0.5 : 0.35) : 0.18),
                radius: 30
            )
            .scaleEffect(isActive ? 1 + boost * 0.05 : 0.95)
            .animation(.easeOut(duration: 0.35), value: isActive)
        }
    }
}
