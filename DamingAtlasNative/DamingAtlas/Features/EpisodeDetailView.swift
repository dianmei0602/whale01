import SwiftUI

struct EpisodeDetailView: View {
    @Environment(ContentRepository.self) private var content
    @Environment(ReadingProgressStore.self) private var readingProgress
    let episodeID: String

    @State private var selectedSheet: EpisodeUtilitySheet?

    private var episode: NarrativeEpisode? {
        content.episode(id: episodeID)
    }

    var body: some View {
        ScrollView {
            if let episode {
                VStack(alignment: .leading, spacing: 18) {
                    EpisodeHeader(episode: episode)
                    EpisodeStartButton(
                        episode: episode,
                        beatID: readingProgress.progress(for: episode.id)?.beatID,
                        sceneTitle: resumeSceneTitle(for: episode)
                    )
                    MetricStrip(values: [
                        ("\(episode.stats.events)", "事件"),
                        ("\(episode.stats.scenes)", "场"),
                        ("\(episode.stats.beats)", "Beat"),
                        ("\(episode.estimatedMinutes)", "分钟")
                    ])

                    EpisodeThreadChart(scenes: episode.scenes)

                    HStack(spacing: 10) {
                        Button {
                            selectedSheet = .action
                        } label: {
                            UtilityLabel(title: "行动数据", symbol: "chart.xyaxis.line")
                        }
                        Button {
                            selectedSheet = .route
                        } label: {
                            UtilityLabel(title: "地点转移", symbol: "map")
                        }
                    }

                    SceneList(episode: episode)

                    CastStrip(
                        people: episode.castIds
                            .compactMap { content.peopleByID[$0] }
                            .sorted { localAppearances($0, in: episode) > localAppearances($1, in: episode) }
                    )
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
        }
        .background(DamingTheme.ground)
        .navigationTitle(episode?.title ?? "集页")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedSheet) { sheet in
            NavigationStack {
                if let episode {
                    switch sheet {
                    case .action: EpisodeActionDataView(episode: episode)
                    case .route: EpisodeRouteView(episode: episode)
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private func localAppearances(_ person: Person, in episode: NarrativeEpisode) -> Int {
        episode.scenes.reduce(0) { count, scene in
            count + (scene.castIds.contains(person.id) ? 1 : 0)
        }
    }

    private func resumeSceneTitle(for episode: NarrativeEpisode) -> String {
        if let sceneID = readingProgress.progress(for: episode.id)?.sceneID,
           let scene = episode.scenes.first(where: { $0.id == sceneID }) {
            return scene.title
        }
        return episode.scenes.first?.title ?? episode.title
    }
}

private struct EpisodeHeader: View {
    let episode: NarrativeEpisode

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("第\(episode.act)幕 · \(episode.primaryThread)")
                    .font(.caption)
                    .foregroundStyle(DamingTheme.accent)
                Spacer()
                Text(String(format: "EP.%02d / 20", episode.no))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(DamingTheme.faint)
            }
            Text(episode.title)
                .font(.system(size: 32, weight: .bold, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            Text(episode.question)
                .font(.system(size: 19, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            Text(episode.intro)
                .font(.system(.subheadline, design: .serif))
                .foregroundStyle(DamingTheme.secondary)
                .lineSpacing(5)
        }
    }
}

private struct EpisodeStartButton: View {
    let episode: NarrativeEpisode
    let beatID: String?
    let sceneTitle: String

    var body: some View {
        NavigationLink(value: AppRoute.reader(episode.id, beatID)) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(beatID == nil ? "从第一场开始" : "继续放映")
                        .font(.headline)
                        .foregroundStyle(DamingTheme.ink)
                    Text(sceneTitle)
                        .font(.caption)
                        .foregroundStyle(DamingTheme.ink.opacity(0.65))
                }
                Spacer()
                Image(systemName: "play.fill")
                    .foregroundStyle(DamingTheme.ink)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 54)
            .background(DamingTheme.paper)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct UtilityLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(title)
        }
        .font(.subheadline)
        .foregroundStyle(DamingTheme.primaryText)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SceneList: View {
    let episode: NarrativeEpisode

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(episode.scenes.count)场 · \(episode.stats.beats)个Beat")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            ForEach(Array(episode.scenes.enumerated()), id: \.element.id) { entry in
                let phase = StoryPhase.forScene(index: entry.offset, count: episode.scenes.count)
                NavigationLink(value: AppRoute.reader(episode.id, entry.element.events.first?.beats.first?.id)) {
                    HStack(alignment: .center, spacing: 10) {
                        Text(String(format: "%02d", entry.element.no))
                            .font(.system(.subheadline, design: .serif).monospacedDigit())
                            .foregroundStyle(DamingTheme.accent)
                            .frame(width: 28, alignment: .leading)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.element.title)
                                .font(.system(.headline, design: .serif))
                                .foregroundStyle(DamingTheme.primaryText)
                                .lineLimit(2)
                            HStack(spacing: 8) {
                                PhaseBadge(phase: phase)
                                Text("\(entry.element.beatCount)Beat · \(entry.element.eventCount)事件")
                                    .font(.caption)
                                    .foregroundStyle(DamingTheme.faint)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(DamingTheme.faint)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 68)
                    .background(DamingTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct CastStrip: View {
    let people: [Person]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本集人物 · \(people.count)")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(people) { person in
                        NavigationLink(value: AppRoute.person(person.id)) {
                            VStack(spacing: 5) {
                                Text(String(person.name.suffix(1)))
                                    .font(.system(.headline, design: .serif))
                                    .foregroundStyle(DamingTheme.secondary)
                                    .frame(width: 36, height: 36)
                                    .background(DamingTheme.raised)
                                    .clipShape(Circle())
                                Text(person.name)
                                    .font(.caption)
                                    .foregroundStyle(DamingTheme.primaryText)
                                    .lineLimit(1)
                            }
                            .frame(width: 70, height: 72)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private enum EpisodeUtilitySheet: String, Identifiable {
    case action, route
    var id: String { rawValue }
}

struct EpisodeActionDataView: View {
    @Environment(\.dismiss) private var dismiss
    let episode: NarrativeEpisode

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(episode.title)
                    .font(.system(size: 28, weight: .bold, design: .serif))
                Text("\(episode.stats.scenes)场 · \(episode.stats.beats)Beat · 主导线：\(episode.dominantThread)")
                    .font(.subheadline)
                    .foregroundStyle(DamingTheme.secondary)
                EpisodeThreadChart(scenes: episode.scenes)
                ForEach(Array(episode.scenes.enumerated()), id: \.element.id) { entry in
                    HStack {
                        Text(String(format: "%02d", entry.element.no))
                            .font(.system(.subheadline, design: .serif).monospacedDigit())
                            .foregroundStyle(DamingTheme.accent)
                            .frame(width: 30, alignment: .leading)
                        Text(entry.element.title)
                            .font(.subheadline)
                        Spacer()
                        Text("\(entry.element.beatCount)B · \(entry.element.eventCount)E")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(DamingTheme.faint)
                    }
                    .padding(10)
                    .background(DamingTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            .padding(20)
        }
        .background(DamingTheme.ground)
        .navigationTitle("行动数据")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("关闭") { dismiss() }
            }
        }
    }
}

struct EpisodeRouteView: View {
    @Environment(\.dismiss) private var dismiss
    let episode: NarrativeEpisode

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(episode.title)
                    .font(.system(size: 28, weight: .bold, design: .serif))
                Text("按场次抽取事件地点；这是叙事动线，不是精确历史坐标。")
                    .font(.subheadline)
                    .foregroundStyle(DamingTheme.secondary)
                ForEach(episode.scenes) { scene in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("第\(scene.no)场")
                                .font(.caption)
                                .foregroundStyle(DamingTheme.accent)
                            Text(scene.title)
                                .font(.headline)
                        }
                        Text(scene.events.map(\.place).filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundStyle(DamingTheme.secondary)
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DamingTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(20)
        }
        .background(DamingTheme.ground)
        .navigationTitle("地点转移")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("关闭") { dismiss() }
            }
        }
    }
}
