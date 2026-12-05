import SwiftUI

struct EpisodeCatalogView: View {
    @Environment(ContentRepository.self) private var content
    @Environment(ReadingProgressStore.self) private var readingProgress

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("五幕二十集")
                        .font(.system(size: 29, weight: .bold, design: .serif))
                        .foregroundStyle(DamingTheme.primaryText)
                    Text("20集 · \(content.narrative.totals.events)个事件 · \(content.narrative.totals.scenes)场 · \(content.narrative.totals.beats)个可追溯Beat")
                        .font(.subheadline)
                        .foregroundStyle(DamingTheme.secondary)
                }

                ForEach(content.bundle.editorial.acts) { act in
                    CatalogActSection(
                        act: act,
                        episodes: content.episodes.filter { $0.act == act.no },
                        progress: readingProgress
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .background(DamingTheme.ground)
        .navigationTitle("全片篇目")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CatalogActSection: View {
    let act: ActEssay
    let episodes: [NarrativeEpisode]
    let progress: ReadingProgressStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text("第\(act.no)幕 · \(act.years)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DamingTheme.accent)
                Text(act.title)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(DamingTheme.primaryText)
                Text(act.opening)
                    .font(.caption)
                    .foregroundStyle(DamingTheme.secondary)
                    .lineLimit(3)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DamingTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            ForEach(episodes) { episode in
                NavigationLink(value: AppRoute.episode(episode.id)) {
                    EpisodeCatalogRow(
                        episode: episode,
                        beatIndex: progress.progress(for: episode.id)?.beatIndex
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct EpisodeCatalogRow: View {
    let episode: NarrativeEpisode
    let beatIndex: Int?

    private var percent: Int {
        guard let beatIndex, episode.stats.beats > 0 else { return 0 }
        return Int((Double(beatIndex + 1) / Double(episode.stats.beats) * 100).rounded())
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(String(format: "%02d", episode.no))
                .font(.system(.subheadline, design: .serif).monospacedDigit())
                .foregroundStyle(DamingTheme.accent)
                .frame(width: 28, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(episode.title)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(DamingTheme.primaryText)
                    .lineLimit(1)
                Text("\(episode.years) · \(episode.stats.events)事件 · \(episode.stats.scenes)场 · \(episode.stats.beats)Beat")
                    .font(.caption)
                    .foregroundStyle(DamingTheme.faint)
                    .lineLimit(1)
            }
            Spacer()
            Text(percent > 0 ? "\(percent)%" : "未读")
                .font(.caption.monospacedDigit())
                .foregroundStyle(DamingTheme.faint)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 66)
        .background(percent > 0 ? DamingTheme.accentDeep : DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
