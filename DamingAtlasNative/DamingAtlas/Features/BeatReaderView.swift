import SwiftUI

struct BeatReaderView: View {
    @Environment(ContentRepository.self) private var content
    @Environment(ReadingProgressStore.self) private var readingProgress
    let episodeID: String
    let initialBeatID: String?

    @State private var selectedSheet: ReaderSheet?
    @State private var currentSceneIndex = 0
    @State private var currentBeatIndex = 0

    private var episode: NarrativeEpisode? {
        content.episode(id: episodeID)
    }

    private var readerBeats: [ReaderBeat] {
        episode?.flattenedBeats ?? []
    }

    private var resumeBeatID: String? {
        initialBeatID
            ?? readingProgress.progress(for: episodeID)?.beatID
            ?? readerBeats.first?.id
    }

    var body: some View {
        Group {
            if let episode {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ReaderOpening(episode: episode)
                            ForEach(Array(episode.scenes.enumerated()), id: \.element.id) { entry in
                                SceneReaderSection(
                                    episode: episode,
                                    scene: entry.element,
                                    sceneIndex: entry.offset,
                                    selectedSheet: $selectedSheet,
                                    onBeatAppear: { beat in
                                        appear(beat: beat, episode: episode)
                                    }
                                )
                            }
                            ReaderEnding(
                                episode: episode,
                                nextEpisode: content.episodes.first { $0.no == episode.no + 1 }
                            )
                        }
                    }
                    .background(DamingTheme.ground)
                    .safeAreaInset(edge: .bottom) {
                        ReaderDock(
                            episode: episode,
                            currentSceneIndex: currentSceneIndex,
                            progress: readerProgress,
                            previous: { scrollToScene(currentSceneIndex - 1, proxy: proxy) },
                            next: { scrollToScene(currentSceneIndex + 1, proxy: proxy) }
                        )
                    }
                    .onAppear {
                        if let resumeBeatID {
                            proxy.scrollTo(resumeBeatID, anchor: .top)
                        }
                    }
                }
            } else {
                ContentUnavailableView("未找到本集", systemImage: "exclamationmark.circle")
            }
        }
        .navigationTitle(episode?.title ?? "阅读")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    selectedSheet = .action
                } label: {
                    Image(systemName: "chart.xyaxis.line")
                }
                .accessibilityLabel("行动数据")
                Button {
                    selectedSheet = .route
                } label: {
                    Image(systemName: "map")
                }
                .accessibilityLabel("地点转移")
            }
        }
        .sheet(item: $selectedSheet) { sheet in
            NavigationStack {
                Group {
                    switch sheet {
                    case .person(let id):
                        PersonDossierView(personID: id)
                    case .event(let id):
                        EventDetailView(eventID: id)
                    case .action:
                        if let episode { EpisodeActionDataView(episode: episode) }
                    case .route:
                        if let episode { EpisodeRouteView(episode: episode) }
                    }
                }
                .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .environment(content)
            .environment(readingProgress)
            .preferredColorScheme(.dark)
        }
    }

    private var readerProgress: Double {
        guard !readerBeats.isEmpty else { return 0 }
        return min(1, Double(currentBeatIndex + 1) / Double(readerBeats.count))
    }

    private func appear(beat: ReaderBeat, episode: NarrativeEpisode) {
        currentSceneIndex = max(0, beat.sceneNo - 1)
        currentBeatIndex = beat.globalIndex
        if readingProgress.progress(for: episode.id)?.beatID != beat.id {
            readingProgress.record(
                episodeID: episode.id,
                sceneID: beat.sceneID,
                beatID: beat.id,
                beatIndex: beat.globalIndex
            )
        }
    }

    private func scrollToScene(_ index: Int, proxy: ScrollViewProxy) {
        guard let episode, episode.scenes.indices.contains(index),
              let beatID = episode.scenes[index].events.first?.beats.first?.id else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            proxy.scrollTo(beatID, anchor: .top)
        }
    }
}

private struct ReaderOpening: View {
    let episode: NarrativeEpisode

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                .font(.system(.body, design: .serif))
                .lineSpacing(7)
                .foregroundStyle(DamingTheme.secondary)
            HStack(spacing: 8) {
                ReaderMetric("\(episode.stats.scenes)场")
                ReaderMetric("\(episode.stats.events)节点")
                ReaderMetric("\(episode.stats.beats)Beat")
                ReaderMetric("约\(episode.estimatedMinutes)分钟")
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 24)
        .background(DamingTheme.surface)
    }
}

private struct SceneReaderSection: View {
    @Environment(ContentRepository.self) private var content
    let episode: NarrativeEpisode
    let scene: NarrativeScene
    let sceneIndex: Int
    @Binding var selectedSheet: ReaderSheet?
    let onBeatAppear: (ReaderBeat) -> Void

    private var phase: StoryPhase {
        StoryPhase.forScene(index: sceneIndex, count: episode.scenes.count)
    }

    private var beats: [ReaderBeat] {
        episode.flattenedBeats.filter { $0.sceneID == scene.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(format: "%02d", scene.no))
                            .font(.system(size: 12, weight: .semibold, design: .serif).monospacedDigit())
                            .foregroundStyle(DamingTheme.accent)
                        Text(phase.rawValue)
                            .font(.caption)
                            .foregroundStyle(DamingTheme.faint)
                    }
                    .frame(width: 44, alignment: .leading)
                    Text(scene.title)
                        .font(.system(size: 26, weight: .bold, design: .serif))
                        .foregroundStyle(DamingTheme.primaryText)
                }
                Text(sceneQuestion)
                    .font(.system(size: 16, design: .serif))
                    .foregroundStyle(DamingTheme.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(scene.castIds.prefix(8), id: \.self) { personID in
                            if let person = contentPerson(personID) {
                                Button(person.name) {
                                    selectedSheet = .person(person.id)
                                }
                                .font(.caption)
                                .foregroundStyle(DamingTheme.secondary)
                                .frame(minHeight: 44)
                                .padding(.horizontal, 11)
                                .background(DamingTheme.surface)
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 14)

            ForEach(Array(beats.enumerated()), id: \.element.id) { entry in
                BeatCard(
                    beat: entry.element,
                    event: entry.element.event,
                    onOpenEvent: { selectedSheet = .event(entry.element.event.id) },
                    onOpenPerson: { selectedSheet = .person($0) }
                )
                .id(entry.element.id)
                .onAppear { onBeatAppear(entry.element) }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("这一幕的代价")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DamingTheme.accent)
                Text(scene.events.last?.cost ?? "原事件未单列代价。")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(DamingTheme.secondary)
                if let hook = scene.events.last?.hook, !hook.isEmpty {
                    Text(hook)
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(DamingTheme.secondary)
                        .padding(.top, 4)
                }
            }
            .padding(16)
            .background(DamingTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }

    private var sceneQuestion: String {
        switch phase {
        case .opening: "局面从何处开始？"
        case .pressure: "压力在这一步怎样形成？"
        case .crossing: "这一节点让哪几条线交汇？"
        case .reversal: "局面为什么在这里转向？"
        case .cost: "谁为这一步付账？"
        case .aftermath: "这次转折留下了什么？"
        }
    }

    private func contentPerson(_ id: String) -> Person? {
        content.peopleByID[id]
    }
}

private struct BeatCard: View {
    let beat: ReaderBeat
    let event: NarrativeEvent
    let onOpenEvent: () -> Void
    let onOpenPerson: (String) -> Void

    @Environment(ContentRepository.self) private var content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(String(format: "%02d", beat.globalIndex + 1))
                    .font(.system(size: 12, weight: .semibold, design: .serif).monospacedDigit())
                    .foregroundStyle(DamingTheme.accent)
                Text(actionLabel(for: beat.beat, event: event))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DamingTheme.primaryText)
                Spacer()
                Text(event.threads.map(threadShort).joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(DamingTheme.faint)
            }

            Button(action: onOpenEvent) {
                HStack {
                    Text(event.title)
                        .font(.caption)
                        .foregroundStyle(DamingTheme.faint)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(DamingTheme.faint)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)

            Text(beat.beat.text)
                .font(.system(size: 18, design: .serif))
                .lineSpacing(8)
                .foregroundStyle(DamingTheme.primaryText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(event.peopleIds.prefix(5), id: \.self) { id in
                        if let person = content.peopleByID[id] {
                            Button(person.name) {
                                onOpenPerson(id)
                            }
                            .font(.caption)
                            .foregroundStyle(DamingTheme.faint)
                            .frame(minHeight: 44)
                            .padding(.horizontal, 10)
                            .background(DamingTheme.raised)
                            .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(beat.beat.beatIndex == 1 ? Color.clear : DamingTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 20)
        .padding(.vertical, 4)
    }

    private func threadShort(_ thread: String) -> String {
        StoryThread(rawValue: thread)?.shortTitle ?? thread
    }
}

private struct ReaderMetric: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(DamingTheme.secondary)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background(DamingTheme.raised)
            .clipShape(Capsule())
    }
}

private struct ReaderDock: View {
    let episode: NarrativeEpisode
    let currentSceneIndex: Int
    let progress: Double
    let previous: () -> Void
    let next: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            ProgressView(value: progress)
                .tint(DamingTheme.accent)
            HStack {
                Button(action: previous) {
                    Image(systemName: "chevron.left")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("上一场")
                .disabled(currentSceneIndex <= 0)
                VStack(spacing: 2) {
                    Text("第\(currentSceneIndex + 1)场 / \(episode.scenes.count)场")
                        .font(.caption)
                        .foregroundStyle(DamingTheme.faint)
                    Text(episode.scenes.indices.contains(currentSceneIndex) ? episode.scenes[currentSceneIndex].title : episode.title)
                        .font(.system(.caption, design: .serif))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                Button(action: next) {
                    Image(systemName: "chevron.right")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("下一场")
                .disabled(currentSceneIndex >= episode.scenes.count - 1)
            }
            .foregroundStyle(DamingTheme.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(DamingTheme.surface)
    }
}

private struct ReaderEnding: View {
    let episode: NarrativeEpisode
    let nextEpisode: NarrativeEpisode?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("片尾结账")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DamingTheme.accent)
            Text(episode.hook)
                .font(.system(size: 25, weight: .semibold, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            if let nextEpisode {
                NavigationLink(value: AppRoute.episode(nextEpisode.id)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("下一集")
                                .font(.caption)
                                .foregroundStyle(DamingTheme.faint)
                            Text(nextEpisode.title)
                                .font(.system(.headline, design: .serif))
                                .foregroundStyle(DamingTheme.primaryText)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .foregroundStyle(DamingTheme.secondary)
                    }
                    .padding(14)
                    .background(DamingTheme.raised)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .padding(.bottom, 30)
        .background(DamingTheme.surface)
    }
}

private enum ReaderSheet: String, Identifiable {
    case person(String)
    case event(String)
    case action
    case route

    var id: String {
        switch self {
        case .person(let id): "person:\(id)"
        case .event(let id): "event:\(id)"
        case .action: "action"
        case .route: "route"
        }
    }
}
