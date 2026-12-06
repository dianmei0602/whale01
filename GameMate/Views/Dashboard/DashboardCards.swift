import SwiftUI
import UIKit

/// 极简音乐卡片：带动态均衡器跳动与细进度条，只有它订阅 currentTime 避免整页刷新。
struct MusicCardView: View {
    @Environment(AudioPlayerService.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let openPlayer: () -> Void

    private static let eqAccent = Color(red: 0.36, green: 0.36, blue: 0.84)

    var body: some View {
        let hasMusic = player.source != .none
        let progress = player.duration > 0
            ? min(1, max(0, player.currentTime / player.duration))
            : (hasMusic ? 0.35 : 0)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: openPlayer) {
                    HStack(spacing: 12) {
                        musicArtwork

                        VStack(alignment: .leading, spacing: 3) {
                            Text(player.source == .none
                                 ? "听点什么"
                                 : (player.title.isEmpty ? "正在播放" : player.title))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(player.source == .none
                                 ? "轻点选专辑或导入音频"
                                 : (player.subtitle.isEmpty ? "沉浸播放" : player.subtitle))
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    if hasMusic {
                        player.togglePlayPause()
                    } else {
                        openPlayer()
                    }
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 38, height: 38)
                        .background(
                            Circle()
                                .fill(Theme.cardHigh)
                                .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                        )
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Self.eqAccent.opacity(0.18))
                        .frame(height: 3.5)
                    Capsule()
                        .fill(Self.eqAccent)
                        .frame(width: max(hasMusic ? 12 : 0, geo.size.width * progress), height: 3.5)
                        .gmAnimation(GMMotion.quick, value: progress)
                }
            }
            .frame(height: 4)
        }
        .glassCard(corner: GlassSoft.rCard, padding: 15, tint: Self.eqAccent)
    }

    @ViewBuilder
    private var musicArtwork: some View {
        ZStack {
            if let image = player.artwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.black.opacity(player.isPlaying ? 0.34 : 0.16))
                    )
            } else {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Self.eqAccent)
                    .frame(width: 46, height: 46)
            }

            MusicEqualizerBars(isPlaying: player.isPlaying && !reduceMotion)
        }
        .frame(width: 46, height: 46)
    }
}

/// 三柱动态均衡器：播放时按不同频率柔和跳动，暂停或 Reduce Motion 时静置。
private struct MusicEqualizerBars: View {
    let isPlaying: Bool

    var body: some View {
        if isPlaying {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                HStack(alignment: .bottom, spacing: 3) {
                    bar(height: 6 + 9 * (0.5 + 0.5 * sin(t * 7.2)))
                    bar(height: 6 + 11 * (0.5 + 0.5 * sin(t * 9.4 + 1.1)))
                    bar(height: 6 + 8 * (0.5 + 0.5 * sin(t * 6.3 + 2.3)))
                }
                .frame(height: 17, alignment: .bottom)
            }
        } else {
            HStack(alignment: .bottom, spacing: 3) {
                bar(height: 6)
                bar(height: 10)
                bar(height: 7)
            }
            .frame(height: 17, alignment: .bottom)
        }
    }

    private func bar(height: CGFloat) -> some View {
        Capsule()
            .fill(Color.white)
            .frame(width: 3, height: height)
    }
}

/// 播放器滑杆：圆角轨道 + 橙色/蓝色圆点，支持松手再 seek 避免拖动卡顿
struct PlayerSlider: View {
    @Binding var value: Double
    var tint: Color
    var knobColor: Color
    var isEnabled: Bool = true
    var commitOnEnd: Bool = false
    var title: String = "进度"

    @State private var dragValue: Double?

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let knob: CGFloat = 18
            let travel = max(width - knob, 1)
            let displayed = dragValue ?? value
            let normalized = CGFloat(min(max(displayed, 0), 1))
            let x = normalized * travel

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.stroke.opacity(0.55))
                    .frame(height: 4)
                Capsule()
                    .fill(tint)
                    .frame(width: x + knob, height: 4)
                Circle()
                    .fill(knobColor)
                    .frame(width: knob, height: knob)
                    .offset(x: x)
                    .shadow(color: knobColor.opacity(0.28), radius: 4, x: 0, y: 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard isEnabled, travel > 0 else { return }
                        let raw = (gesture.location.x - knob / 2) / travel
                        let clamped = Double(min(max(raw, 0), 1))
                        if commitOnEnd {
                            dragValue = clamped
                        } else {
                            value = clamped
                        }
                    }
                    .onEnded { gesture in
                        guard isEnabled, commitOnEnd, travel > 0 else { return }
                        let raw = (gesture.location.x - knob / 2) / travel
                        let clamped = Double(min(max(raw, 0), 1))
                        dragValue = nil
                        value = clamped
                    }
            )
        }
        .frame(height: 22)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int(value * 100))%")
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment:
                value = min(1, value + 0.05)
            case .decrement:
                value = max(0, value - 0.05)
            @unknown default:
                break
            }
        }
    }
}

/// 自选股的迷你 K 线走势：涨红跌绿
struct MiniTrendLine: View {
    let values: [Double]
    let change: Double

    var body: some View {
        GeometryReader { geometry in
            if values.count > 1, let low = values.min(), let high = values.max(), high > low {
                let points = values.map { CGFloat(($0 - low) / (high - low)) }
                Path { path in
                    for (index, value) in points.enumerated() {
                        let x = geometry.size.width * CGFloat(index) / CGFloat(max(points.count - 1, 1))
                        let y = geometry.size.height * (1 - value)
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(GainColor.of(change), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            } else {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: geometry.size.height / 2))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height / 2))
                }
                .stroke(Theme.stroke.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }
}
