import SwiftUI
import UIKit

/// 迷你播放器独立成 View：只有它订阅 currentTime，避免 0.5 秒一次的进度
/// 更新把整个 Today 页 body 一起失效。
struct MusicCardView: View {
    @Environment(AudioPlayerService.self) private var player
    let openPlayer: () -> Void

    var body: some View {
        let hasMusic = player.source != .none
        let progress = Binding<Double>(
            get: { player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0 },
            set: { value in
                guard player.duration > 0 else { return }
                player.seek(to: value * player.duration)
            }
        )
        let volume = Binding<Double>(
            get: { player.volume },
            set: { player.volume = $0 }
        )

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Button {
                    openPlayer()
                } label: {
                    musicArtwork
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        openPlayer()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(player.source == .none ? "听点什么" : (player.title.isEmpty ? "正在播放" : player.title))
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(player.source == .none ? "打开播放器，选专辑或导入音频" : player.subtitle)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 22) {
                        transportButton("backward.fill", size: 19) {
                            guard hasMusic else { return }
                            player.previous()
                        }
                        .disabled(!hasMusic)

                        Button {
                            if hasMusic {
                                player.togglePlayPause()
                            } else {
                                openPlayer()
                            }
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 21, weight: .bold))
                                .foregroundStyle(hasMusic ? Theme.accent : Theme.tertiaryText)
                                .frame(width: 34, height: 30)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(player.isPlaying ? "暂停" : "播放")

                        transportButton("forward.fill", size: 19) {
                            guard hasMusic else { return }
                            player.next()
                        }
                        .disabled(!hasMusic)
                    }
                    .padding(.top, 4)
                    .opacity(hasMusic ? 1 : 0.45)
                }

                Spacer(minLength: 0)

                Circle()
                    .fill(Theme.orange)
                    .frame(width: 8, height: 8)
                    .opacity(player.isPlaying ? 1 : 0.25)
                    .padding(.top, 3)
                    .accessibilityHidden(true)
            }

            PlayerSlider(
                value: progress,
                tint: Theme.accent,
                knobColor: Theme.orange,
                isEnabled: hasMusic,
                commitOnEnd: true,
                title: "播放进度"
            )

            HStack(spacing: 10) {
                Image(systemName: "speaker.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                PlayerSlider(
                    value: volume,
                    tint: Theme.accent,
                    knobColor: Theme.accent,
                    isEnabled: player.source == .file,
                    title: "音量"
                )
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .opacity(player.source == .file ? 1 : 0.45)
        }
        .glassCard(corner: 24, padding: 16)
    }

    private func transportButton(_ icon: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 34, height: 30)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var musicArtwork: some View {
        if let image = player.artwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 3)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.accent.opacity(0.12))
                Image(systemName: "music.note")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 78, height: 78)
        }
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
