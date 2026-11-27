import SwiftUI

/// Siri 风格的光球：音量越大越亮、光晕越开，没声音时轻轻呼吸
struct VoiceOrb: View {
    let level: Double
    let isActive: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let breathe = isActive ? (sin(time * 2.2) + 1) / 2 : 0
            let energy = isActive ? max(level, breathe * 0.22) : 0

            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .fill(Theme.gradient)
                        .opacity(0.22 - Double(ring) * 0.06)
                        .scaleEffect(0.66 + energy * 0.42 + Double(ring) * 0.14)
                        .blur(radius: 8)
                }

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.92),
                                Theme.accent,
                                Theme.accentAlt.opacity(0.92)
                            ],
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 130
                        )
                    )
                    .scaleEffect(0.52 + energy * 0.26)
                    .shadow(color: Theme.accent.opacity(0.45), radius: 26)

                Image(systemName: isActive ? "waveform" : "mic.slash")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, isActive: isActive)
            }
        }
    }
}