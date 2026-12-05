import SwiftUI

/// 实时语音的透明声音柱：音量控制高度，音调控制能量偏左还是偏右。
/// 用 Canvas 逐帧画，避免依赖 Metal 工具链（CI 的 Xcode 默认没装）。
struct VoiceOrb: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let level: Double
    let isActive: Bool
    /// 0…1，低音偏左、高音偏右
    var pitch: Double = 0.5

    private let barCount = 21

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            // 减弱动态效果时只保留随音量变化的静态波形，不做持续漂移
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate

            Canvas { canvas, size in
                let scale = min(size.width, size.height)
                guard scale > 0 else { return }

                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                canvas.clip(to: Path(ellipseIn: CGRect(
                    x: center.x - scale / 2,
                    y: center.y - scale / 2,
                    width: scale,
                    height: scale
                )))
                let activeLevel = isActive ? min(1, max(level, 0.04)) : 0.04
                let pitchPosition = pitch * 2 - 1
                let barWidth = max(1.5, scale * 0.020)
                let spacing = scale * 0.029

                var crisp = Path()
                var glow = Path()

                for index in 0..<barCount {
                    let fi = Double(index)
                    let nx = (fi - 10) / 10

                    // 中间高、两端低的包络
                    let bell = max(0.16, 1 - 0.86 * nx * nx)
                    let pulse = 0.20 + 0.80 * abs(sin(time * 2.3 + fi * 1.15))
                    // 音调决定能量集中在左边还是右边
                    let bump = exp(-pow((nx - pitchPosition) * 2.4, 2))

                    var height = (0.055 + activeLevel * 0.70 * pulse + 0.03 * sin(time * 1.6 + fi * 0.55)) * bell
                    height *= 0.60 + 0.85 * bump

                    // uv 里的 1.0 对应半径，所以高度乘半个短边
                    let halfHeight = max(scale * 0.009, height * scale * 0.5)
                    let x = center.x + (fi - 10) * spacing
                    let rect = CGRect(
                        x: x - barWidth / 2,
                        y: center.y - halfHeight,
                        width: barWidth,
                        height: halfHeight * 2
                    )
                    let bar = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                    crisp.addPath(bar)

                    let glowRect = rect.insetBy(dx: -barWidth * 0.7, dy: -barWidth * 0.7)
                    glow.addPath(Path(roundedRect: glowRect, cornerRadius: barWidth))
                }

                let tint = Color(
                    red: 0.10 + 0.18 * pitch,
                    green: 0.72 - 0.17 * pitch,
                    blue: 1.0
                )
                let brightness = 0.90 + activeLevel * 0.10

                canvas.drawLayer { layer in
                    layer.addFilter(.blur(radius: barWidth * 1.6))
                    layer.fill(glow, with: .color(tint.opacity(0.16)))
                }
                canvas.fill(crisp, with: .color(tint.opacity(brightness)))
            }
        }
        .accessibilityHidden(true)
    }
}
