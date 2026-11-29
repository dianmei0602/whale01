import SwiftUI

/// 实时语音光球：按 HTML 预览的比例还原旋转底色、四个色斑、边缘压暗和高光。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    private struct Blob {
        let color: Color
        let x: CGFloat
        let y: CGFloat
        let diameter: CGFloat
        let period: Double
        let phase: Double
    }

    private let baseColors: [Color] = [
        Color(red: 0.36, green: 0.35, blue: 1.00),
        Color(red: 0.18, green: 0.55, blue: 1.00),
        Color(red: 0.26, green: 0.88, blue: 0.85),
        Color(red: 0.95, green: 0.43, blue: 0.77),
        Color(red: 0.60, green: 0.42, blue: 1.00)
    ]

    private let blobs: [Blob] = [
        Blob(color: Color(red: 1.00, green: 0.46, blue: 0.83), x: 0.28, y: 0.30, diameter: 0.64, period: 7.0, phase: 0.0),
        Blob(color: Color(red: 0.25, green: 0.48, blue: 1.00), x: 0.73, y: 0.39, diameter: 0.58, period: 8.4, phase: 1.7),
        Blob(color: Color(red: 0.21, green: 0.94, blue: 0.82), x: 0.34, y: 0.78, diameter: 0.52, period: 6.6, phase: 3.4),
        Blob(color: Color(red: 1.00, green: 0.71, blue: 0.42), x: 0.74, y: 0.70, diameter: 0.44, period: 9.2, phase: 5.1)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isActive)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let boost = CGFloat(isActive ? min(1, max(level, 0.06)) : 0)

            ZStack {
                Circle()
                    .fill(AngularGradient(colors: baseColors + [baseColors[0]], center: .center))
                    .rotationEffect(.degrees(time * 16))
                    .blur(radius: 12)
                    .scaleEffect(0.88 + boost * 0.08)

                Canvas { gc, size in
                    let side = min(size.width, size.height)
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)

                    for blob in blobs {
                        let angle = 2 * Double.pi * time / blob.period + blob.phase
                        let driftX = CGFloat(sin(angle)) * side * 0.08
                        let driftY = CGFloat(sin(angle * 1.27 + 0.7)) * side * 0.06
                        let x = center.x + (blob.x - 0.5) * side + driftX
                        let y = center.y + (blob.y - 0.5) * side + driftY
                        let scale = 1 + 0.08 * sin(angle * 1.1 + 0.4) + Double(boost) * 0.10
                        let blobRadius = side * blob.diameter / 2 * CGFloat(scale)
                        let rect = CGRect(
                            x: x - blobRadius,
                            y: y - blobRadius,
                            width: blobRadius * 2,
                            height: blobRadius * 2
                        )

                        gc.drawLayer { layer in
                            layer.addFilter(.blur(radius: side * 0.055))
                            layer.blendMode = .screen
                            layer.fill(
                                Path(ellipseIn: rect),
                                with: .radialGradient(
                                    Gradient(colors: [blob.color.opacity(0.96), blob.color.opacity(0)]),
                                    center: CGPoint(x: x, y: y),
                                    startRadius: 0,
                                    endRadius: blobRadius
                                )
                            )
                        }
                    }
                }
                .opacity(isActive ? 1 : 0.55)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(isActive ? 0.55 : 0.30), .clear],
                            center: UnitPoint(x: 0.34, y: 0.28),
                            startRadius: 0,
                            endRadius: 76
                        )
                    )
                    .blendMode(.softLight)
                    .scaleEffect(0.92)

                // 边缘压暗，让球体有厚度，边界也更清楚
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.clear, Color.black.opacity(colorScheme == .dark ? 0.30 : 0.16)],
                            center: .center,
                            startRadius: 44,
                            endRadius: 95
                        )
                    )
            }
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.40 : 0.60),
                            Color.white.opacity(0.04),
                            Color.black.opacity(colorScheme == .dark ? 0.10 : 0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(
                color: baseColors[0].opacity(isActive ? (colorScheme == .dark ? 0.30 : 0.20) : 0.12),
                radius: 26
            )
            .shadow(
                color: baseColors[2].opacity(isActive ? (colorScheme == .dark ? 0.16 : 0.10) : 0.06),
                radius: 54
            )
            .scaleEffect(isActive ? 1 + boost * 0.04 : 0.96)
            .animation(.easeOut(duration: 0.35), value: isActive)
        }
    }
}
