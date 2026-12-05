import Foundation
import Observation

enum ContentRepositoryError: LocalizedError {
    case missingBundle
    case invalidBundle(Error)
    case missingNarrative
    case invalidNarrative(Error)

    var errorDescription: String? {
        switch self {
        case .missingBundle: "应用内缺少 content-bundle.json。"
        case .invalidBundle(let error): "内容包无法解析：\(error.localizedDescription)"
        case .missingNarrative: "应用内缺少 narrative-data.json。"
        case .invalidNarrative(let error): "叙事数据无法解析：\(error.localizedDescription)"
        }
    }
}

@MainActor
@Observable
final class ContentRepository {
    let bundle: ContentBundle
    let narrative: NarrativeData
    let peopleByID: [String: Person]
    let eventsByID: [String: HistoryEvent]
    let chaptersByNumber: [Int: Chapter]
    let sourcesByID: [String: SourceDocument]
    let memorialsByID: [String: Memorial]
    let worksByID: [String: ReferenceWork]
    let episodeByID: [String: NarrativeEpisode]
    let episodes: [NarrativeEpisode]

    init(bundle: ContentBundle, narrative: NarrativeData) {
        self.bundle = bundle
        self.narrative = narrative
        peopleByID = Dictionary(uniqueKeysWithValues: bundle.people.map { ($0.id, $0) })
        eventsByID = Dictionary(uniqueKeysWithValues: bundle.events.map { ($0.id, $0) })
        chaptersByNumber = Dictionary(uniqueKeysWithValues: bundle.chapters.map { ($0.no, $0) })
        sourcesByID = Dictionary(uniqueKeysWithValues: bundle.sources.map { ($0.id, $0) })
        memorialsByID = Dictionary(uniqueKeysWithValues: bundle.memorials.map { ($0.id, $0) })
        worksByID = Dictionary(uniqueKeysWithValues: bundle.works.map { ($0.id, $0) })
        episodes = narrative.episodes.sorted { $0.no < $1.no }
        episodeByID = Dictionary(uniqueKeysWithValues: episodes.map { ($0.id, $0) })
    }

    static func loadBundledAsync() async throws -> ContentRepository {
        guard let contentURL = Bundle.main.url(forResource: "content-bundle", withExtension: "json") else {
            throw ContentRepositoryError.missingBundle
        }
        guard let narrativeURL = Bundle.main.url(forResource: "narrative-data", withExtension: "json") else {
            throw ContentRepositoryError.missingNarrative
        }
        let contentPath = contentURL.path
        let narrativePath = narrativeURL.path
        let documents = try await Task.detached(priority: .userInitiated) {
            let decoder = JSONDecoder()
            let content: ContentBundle
            do {
                let contentData = try Data(contentsOf: URL(fileURLWithPath: contentPath), options: .mappedIfSafe)
                content = try decoder.decode(ContentBundle.self, from: contentData)
            } catch {
                throw ContentRepositoryError.invalidBundle(error)
            }
            do {
                let narrativeData = try Data(contentsOf: URL(fileURLWithPath: narrativePath), options: .mappedIfSafe)
                let narrative = try decoder.decode(NarrativeData.self, from: narrativeData)
                return LoadedDocuments(content: content, narrative: narrative)
            } catch {
                throw ContentRepositoryError.invalidNarrative(error)
            }
        }.value
        return ContentRepository(bundle: documents.content, narrative: documents.narrative)
    }

    func episode(id: String) -> NarrativeEpisode? {
        episodeByID[id]
    }

    func act(for episode: NarrativeEpisode) -> ActEssay? {
        guard bundle.editorial.acts.indices.contains(episode.act - 1) else { return nil }
        return bundle.editorial.acts[episode.act - 1]
    }

    func search(_ query: String) -> [SearchHit] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard needle.count >= 2 else { return [] }
        let people = bundle.people
            .filter { "\($0.name) \($0.role) \($0.side) \($0.bio)".localizedCaseInsensitiveContains(needle) }
            .prefix(8)
            .map { SearchHit(route: .person($0.id), title: $0.name, subtitle: "\($0.role) · \($0.years)") }
        let events = bundle.events
            .filter { "\($0.title) \($0.place) \($0.text)".localizedCaseInsensitiveContains(needle) }
            .prefix(8)
            .map { SearchHit(route: .event($0.id), title: $0.title, subtitle: "\($0.time.display) · \($0.place)") }
        return Array(people) + Array(events)
    }
}

private struct LoadedDocuments: @unchecked Sendable {
    let content: ContentBundle
    let narrative: NarrativeData
}

struct SearchHit: Identifiable {
    var id: String { route.id }
    let route: AppRoute
    let title: String
    let subtitle: String
}
