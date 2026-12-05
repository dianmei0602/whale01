import Foundation

@main
enum ContentBundleDecodeSmoke {
    @MainActor
    static func main() throws {
        let url = URL(fileURLWithPath: "DamingAtlas/Resources/content-bundle.json")
        let data = try Data(contentsOf: url)
        let bundle = try JSONDecoder().decode(ContentBundle.self, from: data)
        precondition(bundle.people.count == 208)
        precondition(bundle.events.count == 238)
        precondition(bundle.chapters.count == 20)
        precondition(bundle.people.allSatisfy {
            !$0.bio.isEmpty && !$0.arc.isEmpty && !$0.eventIds.isEmpty && !$0.sourceRefs.isEmpty
        })
        let corePeople = bundle.people.filter { $0.contentTier == "core" }
        precondition(corePeople.count == 31)
        precondition(corePeople.allSatisfy {
            $0.stages.count >= 5 && !$0.memoir.isEmpty && $0.deeds.count >= 6
        })
        precondition(bundle.memorials.count == 8)
        precondition(bundle.works.count == 15)

        let narrativeURL = URL(fileURLWithPath: "DamingAtlas/Resources/narrative-data.json")
        let narrativeData = try Data(contentsOf: narrativeURL)
        let narrative = try JSONDecoder().decode(NarrativeData.self, from: narrativeData)
        precondition(narrative.episodes.count == 20)
        precondition(narrative.totals.scenes == 170)
        precondition(narrative.totals.beats == 1087)
        precondition(narrative.totals.events == 238)
        precondition(narrative.episodes.allSatisfy { (6...10).contains($0.scenes.count) })
        let repository = ContentRepository(bundle: bundle, narrative: narrative)
        precondition(repository.episodes.count == 20)
        precondition(repository.episode(id: "ep09")?.stats.beats == 50)
        precondition(repository.episode(id: "ep19")?.stats.beats == 107)

        let eventsByID = Dictionary(uniqueKeysWithValues: bundle.events.map { ($0.id, $0) })
        var seen = Set<String>()
        var beatCount = 0
        for episode in narrative.episodes {
            precondition(episode.question.hasSuffix("？"))
            precondition(episode.flattenedBeats.count == episode.stats.beats)
            for scene in episode.scenes {
                for event in scene.events {
                    guard let source = eventsByID[event.id] else {
                        preconditionFailure("Missing source event \(event.id)")
                    }
                    precondition((2...5).contains(event.beats.count))
                    precondition(event.beats.map(\.text).joined() == source.text)
                    precondition(seen.insert(event.id).inserted)
                    beatCount += event.beats.count
                }
            }
        }
        precondition(seen.count == bundle.events.count)
        precondition(beatCount == narrative.totals.beats)
        precondition(narrative.episodes[0].flattenedBeats.first?.phase == .opening)
        precondition(narrative.episodes[0].flattenedBeats.last?.phase == .aftermath)

        let suiteName = "com.damingatlas.smoke"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            preconditionFailure("Could not create test defaults")
        }
        defaults.removePersistentDomain(forName: suiteName)
        let progress = ReadingProgressStore(defaults: defaults)
        let firstEpisode = narrative.episodes[0]
        let firstBeat = firstEpisode.scenes[0].events[0].beats[0]
        progress.record(
            episodeID: firstEpisode.id,
            sceneID: firstEpisode.scenes[0].id,
            beatID: firstBeat.id,
            beatIndex: 0
        )
        precondition(progress.progress(for: firstEpisode.id)?.beatID == firstBeat.id)
        precondition(progress.mostRecentEpisode?.episodeID == firstEpisode.id)

        print("decoded \(bundle.people.count) people (\(corePeople.count) core dossiers), \(narrative.episodes.count) episodes, \(narrative.totals.scenes) scenes, \(narrative.totals.beats) beats; progress restored")
    }
}
