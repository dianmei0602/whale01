import SwiftUI

struct ActionAtlasView: View {
    @Environment(ContentRepository.self) private var content

    private var peaks: [StoryThread: [NarrativeEpisode]] {
        Dictionary(uniqueKeysWithValues: StoryThread.allCases.map { thread in
            let sorted = content.episodes.sorted {
                ($0.threadIntensity[thread.rawValue]?.score ?? 0) > ($1.threadIntensity[thread.rawValue]?.score ?? 0)
            }
            return (thread, Array(sorted.prefix(3)))
        })
    }

    private var totalChars: Int {
        content.episodes
            .flatMap(\.scenes)
            .flatMap(\.events)
            .reduce(0) { $0 + $1.textLength }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("全片行动总图")
                        .font(.system(size: 29, weight: .bold, design: .serif))
                        .foregroundStyle(DamingTheme.primaryText)
                    Text("从 1351 到 1662：\(content.narrative.totals.episodes)集、\(content.narrative.totals.scenes)场、\(content.narrative.totals.beats)个Beat、\(content.narrative.totals.events)个史实节点。")
                        .font(.subheadline)
                        .foregroundStyle(DamingTheme.secondary)
                }

                MetricStrip(values: [
                    ("\(totalChars / 1000)k", "正文汉字"),
                    ("\(content.narrative.totals.cast)", "人物"),
                    ("\(content.bundle.relations.count)", "关系")
                ])

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("五幕三线")
                            .font(.system(.headline, design: .serif))
                            .foregroundStyle(DamingTheme.primaryText)
                        Spacer()
                        Text("横向滑动")
                            .font(.caption)
                            .foregroundStyle(DamingTheme.faint)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        SeriesThreadChart(episodes: content.episodes)
                            .frame(width: 920, height: 230)
                    }
                    ThreadLegend()
                }
                .padding(14)
                .background(DamingTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                ForEach(StoryThread.allCases) { thread in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Capsule().fill(thread.color).frame(width: 16, height: 3)
                            Text("\(thread.shortTitle)峰值")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(DamingTheme.primaryText)
                        }
                        ForEach(peaks[thread] ?? []) { episode in
                            HStack {
                                Text(String(format: "EP.%02d", episode.no))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(DamingTheme.accent)
                                Text(episode.title)
                                    .font(.caption)
                                    .foregroundStyle(DamingTheme.secondary)
                                Spacer()
                                Text("\(episode.threadIntensity[thread.rawValue]?.score ?? 0)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(DamingTheme.faint)
                            }
                        }
                    }
                    .padding(14)
                    .background(DamingTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("二十集")
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(DamingTheme.primaryText)
                    ForEach(content.episodes) { episode in
                        NavigationLink(value: AppRoute.episode(episode.id)) {
                            HStack(spacing: 10) {
                                Text(String(format: "%02d", episode.no))
                                    .font(.system(.caption, design: .serif).monospacedDigit())
                                    .foregroundStyle(DamingTheme.accent)
                                    .frame(width: 24, alignment: .leading)
                                Text(episode.title)
                                    .font(.system(.subheadline, design: .serif))
                                    .foregroundStyle(DamingTheme.primaryText)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(episode.stats.beats)Beat")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(DamingTheme.faint)
                            }
                            .frame(minHeight: 46)
                            .padding(.horizontal, 10)
                            .background(DamingTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .background(DamingTheme.ground)
        .navigationTitle("全片数据")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SeriesThreadChart: View {
    let episodes: [NarrativeEpisode]

    var body: some View {
        Canvas { context, size in
            let left: CGFloat = 28
            let right: CGFloat = 16
            let top: CGFloat = 28
            let height: CGFloat = 142
            let denominator = max(1, episodes.count - 1)

            for tick in 0...2 {
                var grid = Path()
                let y = top + CGFloat(tick) / 2 * height
                grid.move(to: CGPoint(x: left, y: y))
                grid.addLine(to: CGPoint(x: size.width - right, y: y))
                context.stroke(grid, with: .color(DamingTheme.separator), lineWidth: 1)
            }

            for thread in StoryThread.allCases {
                var path = Path()
                for (index, episode) in episodes.enumerated() {
                    let score = Double(episode.threadIntensity[thread.rawValue]?.score ?? 0) / 100
                    let x = left + CGFloat(index) / CGFloat(denominator) * (size.width - left - right)
                    let y = top + (1 - score) * height
                    if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                context.stroke(
                    path,
                    with: .color(thread.color),
                    style: StrokeStyle(
                        lineWidth: thread == .frontier ? 2.5 : 1.5,
                        dash: thread == .finance ? [5, 4] : thread == .faction ? [2, 4] : []
                    )
                )
            }

            for (index, episode) in episodes.enumerated() {
                let x = left + CGFloat(index) / CGFloat(denominator) * (size.width - left - right)
                context.draw(
                    Text("\(episode.no)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(DamingTheme.faint),
                    at: CGPoint(x: x, y: top + height + 22)
                )
            }
        }
        .accessibilityElement()
        .accessibilityLabel("二十集边患、财政、党争三线行动动线")
    }
}
