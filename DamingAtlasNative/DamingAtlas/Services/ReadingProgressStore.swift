import Foundation
import Observation

struct StoredRoute: Codable, Hashable, Identifiable {
    var id: String { "\(kind):\(routeID)" }
    let kind: String
    let routeID: String
    let title: String
    let updatedAt: Date

    init(route: AppRoute, title: String) {
        self.title = title
        updatedAt = .now
        switch route {
        case .episode(let id): kind = "episode"; routeID = id
        case .reader(let episodeID, let beatID):
            kind = "reader"
            routeID = "\(episodeID)|\(beatID ?? "")"
        case .person(let id): kind = "person"; routeID = id
        case .event(let id): kind = "event"; routeID = id
        case .chapter(let id): kind = "chapter"; routeID = String(id)
        case .library: kind = "library"; routeID = "all"
        case .memorial(let id): kind = "memorial"; routeID = id
        case .work(let id): kind = "work"; routeID = id
        case .source(let id): kind = "source"; routeID = id
        }
    }

    var route: AppRoute? {
        switch kind {
        case "episode": return .episode(routeID)
        case "reader":
            let parts = routeID.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            guard let episodeID = parts.first.map(String.init) else { return nil }
            let beatID = parts.count > 1 && !parts[1].isEmpty ? String(parts[1]) : nil
            return .reader(episodeID, beatID)
        case "person": return .person(routeID)
        case "event": return .event(routeID)
        case "chapter": return Int(routeID).map(AppRoute.chapter)
        case "library": return .library
        case "memorial": return .memorial(routeID)
        case "work": return .work(routeID)
        case "source": return .source(routeID)
        default: return nil
        }
    }
}

struct EpisodeReadingProgress: Codable, Hashable {
    let episodeID: String
    let sceneID: String
    let beatID: String
    let beatIndex: Int
    let updatedAt: Date
}

@MainActor
@Observable
final class ReadingProgressStore {
    private let lastKey = "dam.lastRead.v1"
    private let bookmarksKey = "dam.bookmarks.v1"
    private let episodeProgressKey = "dam.episodeProgress.v1"
    private let defaults: UserDefaults
    var lastRead: StoredRoute?
    var bookmarks: [StoredRoute]
    var episodeProgress: [String: EpisodeReadingProgress]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lastRead = Self.decode(StoredRoute.self, key: lastKey, defaults: defaults)
        bookmarks = Self.decode([StoredRoute].self, key: bookmarksKey, defaults: defaults) ?? []
        episodeProgress = Self.decode([String: EpisodeReadingProgress].self, key: episodeProgressKey, defaults: defaults) ?? [:]
    }

    func record(route: AppRoute, title: String) {
        lastRead = StoredRoute(route: route, title: title)
        encode(lastRead, key: lastKey)
    }

    func toggleBookmark(route: AppRoute, title: String) {
        let item = StoredRoute(route: route, title: title)
        if let index = bookmarks.firstIndex(where: { $0.id == item.id }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(item, at: 0)
        }
        encode(bookmarks, key: bookmarksKey)
    }

    func isBookmarked(_ route: AppRoute) -> Bool {
        bookmarks.contains { $0.route == route }
    }

    func progress(for episodeID: String) -> EpisodeReadingProgress? {
        episodeProgress[episodeID]
    }

    func record(episodeID: String, sceneID: String, beatID: String, beatIndex: Int) {
        episodeProgress[episodeID] = EpisodeReadingProgress(
            episodeID: episodeID,
            sceneID: sceneID,
            beatID: beatID,
            beatIndex: beatIndex,
            updatedAt: .now
        )
        encode(episodeProgress, key: episodeProgressKey)
    }

    var mostRecentEpisode: EpisodeReadingProgress? {
        episodeProgress.values.max { $0.updatedAt < $1.updatedAt }
    }

    private func encode<T: Encodable>(_ value: T?, key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private static func decode<T: Decodable>(_ type: T.Type, key: String, defaults: UserDefaults) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
