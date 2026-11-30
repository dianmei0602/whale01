import SwiftUI

/// 实时语音的音频波动球：横向声波 + 外圈音频柱，跟随说话音量起伏。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let energy = CGFloat(isActive ? min(1, max(level, 0.04)) : 0.04)
            let breathe = CGFloat(sin(time * 1.5)) * 0.004

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isDark
                                ? [
                                    Color(red: 0.07, green: 0.16, blue: 0.32),
                                    Color(red: 0.02, green: 0.04, blue: 0.10)
                                ]
                                : [
                                    Color(red: 0.64, green: 0.88, blue: 1.0),
                                    Color(red: 0.17, green: 0.52, blue: 0.94)
                                ],
                            center: UnitPoint(x: 0.34, y: 0.26),
                            startRadius: 2,
                            endRadius: 110
                        )
                    )

                Canvas { gc, size in
                    let side = min(size.width, size.height)
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = side / 2

                    gc.clip(
                        to: Path(
                            ellipseIn: CGRect(
                                x: center.x - radius,
                                y: center.y - radius,
                                width: side,
                                height: side
                            )
                        )
                    )

                    // 横向声波：中间幅度大，两侧收窄
                    for line in 0..<7 {
                        let baseY = center.y + CGFloat(line - 3) * radius * 0.18
                        var path = Path()
                        var isFirst = true
                        var x: CGFloat = 0

                        while x <= size.width {
                            let nx = Double(x / size.width)
                            let envelope = sin(nx * .pi)
                            let phase = nx * 9 + time * (1.4 + Double(line) * 0.12) + Double(line) * 0.9
                            let amplitude = (1.2 + energy * 9) * CGFloat(envelope)
                            let y = baseY + CGFloat(sin(phase)) * amplitude

                            if isFirst {
                                path.move(to: CGPoint(x: x, y: y))
                                isFirst = false
                            } else {
                                path.addLine(to: CGPoint(x: x, y: y))
                            }
                            x += 2
                        }

                        let color = line % 2 == 0
                            ? Color(red: 0.42, green: 0.84, blue: 1.0)
                            : Color(red: 0.35, green: 0.60, blue: 1.0)
                        gc.stroke(
                            path,
                            with: .linearGradient(
                                Gradient(colors: [
                                    color.opacity(0.04),
                                    color.opacity(isDark ? 0.92 : 0.78),
                                    color.opacity(0.04)
                                ]),
                                startPoint: CGPoint(x: 0, y: center.y),
                                endPoint: CGPoint(x: size.width, y: center.y)
                            ),
                            style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
                        )
                    }

                    // 外圈音频柱
                    let bars = 56
                    for bar in 0..<bars {
                        let angle = Double(bar) / Double(bars) * 2 * .pi + time * 0.25
                        let pulse = 0.45 + 0.55 * abs(sin(time * 2.2 + Double(bar) * 0.35))
                        let amplitude = (isActive ? energy : 0.04) * CGFloat(pulse)
                        let inner = radius * 0.80
                        let outer = radius * (0.84 + 0.12 * amplitude)

                        var path = Path()
                        path.move(to: CGPoint(
                            x: center.x + CGFloat(cos(angle)) * inner,
                            y: center.y + CGFloat(sin(angle)) * inner
                        ))
                        path.addLine(to: CGPoint(
                            x: center.x + CGFloat(cos(angle)) * outer,
                            y: center.y + CGFloat(sin(angle)) * outer
                        ))

                        gc.stroke(
                            path,
                            with: .color(
                                Color(red: 0.45, green: 0.80, blue: 1.0)
                                    .opacity(0.14 + 0.62 * Double(amplitude))
                            ),
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                        )
                    }
                }
                .blendMode(.screen)

                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.42 : 0.72),
                                Color(red: 0.40, green: 0.80, blue: 1.0).opacity(0.50),
                                .clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .shadow(
                color: Color(red: 0.30, green: 0.65, blue: 1.0)
                    .opacity(isActive ? 0.45 : 0.24),
                radius: isActive ? 28 : 20
            )
            .scaleEffect((isActive ? 1 + energy * 0.05 : 0.97) + breathe)
        }
    }
}