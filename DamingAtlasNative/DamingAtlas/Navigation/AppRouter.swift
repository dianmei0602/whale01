import Foundation
import Observation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, episodes, people, atlas, choice

    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: "放映"
        case .episodes: "20集"
        case .people: "人物"
        case .atlas: "全图"
        case .choice: "甲申"
        }
    }

    var symbol: String {
        switch self {
        case .home: "play.rectangle"
        case .episodes: "rectangle.stack"
        case .people: "person.2"
        case .atlas: "chart.xyaxis.line"
        case .choice: "seal"
        }
    }
}

enum AppRoute: Hashable, Identifiable {
    case episode(String)
    case reader(String, String?)
    case person(String)
    case event(String)
    case chapter(Int)
    case library
    case memorial(String)
    case work(String)
    case source(String)

    var id: String {
        switch self {
        case .episode(let id): "episode:\(id)"
        case .reader(let episodeID, let beatID): "reader:\(episodeID):\(beatID ?? "resume")"
        case .person(let id): "person:\(id)"
        case .event(let id): "event:\(id)"
        case .chapter(let id): "chapter:\(id)"
        case .library: "library"
        case .memorial(let id): "memorial:\(id)"
        case .work(let id): "work:\(id)"
        case .source(let id): "source:\(id)"
        }
    }
}

@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var homePath: [AppRoute] = []
    var episodesPath: [AppRoute] = []
    var peoplePath: [AppRoute] = []
    var atlasPath: [AppRoute] = []
    var choicePath: [AppRoute] = []

    func push(_ route: AppRoute) {
        switch selectedTab {
        case .home: homePath.append(route)
        case .episodes: episodesPath.append(route)
        case .people: peoplePath.append(route)
        case .atlas: atlasPath.append(route)
        case .choice: choicePath.append(route)
        }
    }
}
