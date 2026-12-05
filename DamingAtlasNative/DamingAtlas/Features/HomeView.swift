import SwiftUI

struct HomeView: View {
    @Environment(ContentRepository.self) private var content
    @Environment(ReadingProgressStore.self) private var readingProgress
    @Environment(AppRouter.self) private var router

    private var resumeEpisode: NarrativeEpisode {
        if let recent = readingProgress.mostRecentEpisode,
           let episode = content.episode(id: recent.episodeID) {
            return episode
        }
        return content.episodes[0]
    }

    private var resumeBeatID: String? {
        readingProgress.progress(for: resumeEpisode.id)?.beatID
    }

    private var resumeSceneTitle: String {
        if let sceneID = readingProgress.progress(for: resumeEpisode.id)?.sceneID,
           let scene = resumeEpisode.scenes.first(where: { $0.id == sceneID }) {
            return scene.title
        }
        return resumeEpisode.scenes.first?.title ?? resumeEpisode.title
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HomeHeader()

                NavigationLink(value: AppRoute.reader(resumeEpisode.id, resumeBeatID)) {
                    EpisodePoster(episode: resumeEpisode)
                }
                .buttonStyle(.plain)

                NavigationLink(value: AppRoute.reader(resumeEpisode.id, resumeBeatID)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(resumeBeatID == nil ? "开始第一场" : "继续放映")
                                .font(.headline)
                                .foregroundStyle(DamingTheme.ink)
                            Text(resumeSceneTitle)
                                .font(.caption)
                                .foregroundStyle(DamingTheme.ink.opacity(0.66))
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                            .foregroundStyle(DamingTheme.ink)
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: 54)
                    .background(DamingTheme.paper)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    router.selectedTab = .episodes
                } label: {
                    Text("看完整篇目 · \(content.narrative.totals.scenes)场 · \(content.narrative.totals.beats)个Beat")
                        .font(.subheadline)
                        .foregroundStyle(DamingTheme.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }

                MetricStrip(values: [
                    ("20", "集"),
                    ("\(content.narrative.totals.scenes)", "场"),
                    ("\(content.narrative.totals.beats)", "Beat"),
                    ("\(content.narrative.totals.events)", "事件")
                ])

                ActRail(activeAct: resumeEpisode.act)

                ThreadOverview()

                NavigationLink(value: AppRoute.library) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("典籍与研究资料")
                                .font(.headline)
                                .foregroundStyle(DamingTheme.primaryText)
                            Text("三线、制度、奏疏、文献与史料来源")
                                .font(.caption)
                                .foregroundStyle(DamingTheme.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(DamingTheme.faint)
                    }
                    .padding(16)
                    .background(DamingTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(DamingTheme.ground)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct HomeHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("大明王朝")
                    .font(.system(size: 27, weight: .bold, design: .serif))
                    .foregroundStyle(DamingTheme.primaryText)
                Spacer()
                Text("五幕 · 二十集")
                    .font(.caption)
                    .foregroundStyle(DamingTheme.faint)
            }
            Text("从元末起兵到南明余波 · 1351—1662")
                .font(.subheadline)
                .foregroundStyle(DamingTheme.secondary)
        }
    }
}

private struct ActRail: View {
    @Environment(ContentRepository.self) private var content
    let activeAct: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("全片结构")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            HStack(spacing: 3) {
                ForEach(content.bundle.editorial.acts) { act in
                    VStack(alignment: .leading, spacing: 4) {
                        Rectangle()
                            .fill(act.no == activeAct ? DamingTheme.accent : DamingTheme.raised)
                            .frame(height: 3)
                        Text(act.title.split(separator: "·").first.map(String.init) ?? act.title)
                            .font(.system(size: 11, weight: .medium, design: .serif))
                            .lineLimit(1)
                        Text(act.years)
                            .font(.system(size: 11))
                            .foregroundStyle(DamingTheme.faint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.top, 8)
    }
}

private struct ThreadOverview: View {
    @Environment(ContentRepository.self) private var content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("贯穿全片的三条线")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            ForEach(Array(content.bundle.editorial.threads.enumerated()), id: \.element.id) { entry in
                HStack(alignment: .top, spacing: 12) {
                    Capsule()
                        .fill(threadColor(entry.offset))
                        .frame(width: 4, height: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.element.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(DamingTheme.primaryText)
                        Text(entry.element.logic)
                            .font(.caption)
                            .foregroundStyle(DamingTheme.secondary)
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding(16)
        .background(DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func threadColor(_ index: Int) -> Color {
        [DamingTheme.frontier, DamingTheme.finance, DamingTheme.faction][index % 3]
    }
}
