import SwiftUI

/// 实时语音的透明声音柱：音量控制高度，音调控制能量偏左还是偏右。
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool
    /// 0…1，低音偏左、高音偏右
    var pitch: Double = 0.5

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let time = context.date.timeIntervalSinceReferenceDate

            GeometryReader { geometry in
                Rectangle()
                    .fill(.black)
                    .colorEffect(
                        ShaderLibrary.default.voiceBars(
                            .float2(Float(geometry.size.width), Float(geometry.size.height)),
                            .float(Float(time)),
                            .float(Float(isActive ? min(1, max(level, 0.04)) : 0.04)),
                            .float(Float(min(1, max(pitch, 0))))
                        )
                    )
            }
        }
        .accessibilityHidden(true)
    }
}