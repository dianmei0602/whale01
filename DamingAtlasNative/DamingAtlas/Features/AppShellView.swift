import Foundation
import SwiftUI

struct AppShellView: View {
    @Environment(ContentRepository.self) private var content
    @State private var router = AppRouter()
    @State private var readingProgress = ReadingProgressStore()

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            NavigationStack(path: $router.homePath) {
                HomeView()
                    .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .tag(AppTab.home)
            .tabItem { Label(AppTab.home.title, systemImage: AppTab.home.symbol) }

            NavigationStack(path: $router.episodesPath) {
                EpisodeCatalogView()
                    .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .tag(AppTab.episodes)
            .tabItem { Label(AppTab.episodes.title, systemImage: AppTab.episodes.symbol) }

            NavigationStack(path: $router.peoplePath) {
                PeopleView()
                    .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .tag(AppTab.people)
            .tabItem { Label(AppTab.people.title, systemImage: AppTab.people.symbol) }

            NavigationStack(path: $router.atlasPath) {
                ActionAtlasView()
                    .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .tag(AppTab.atlas)
            .tabItem { Label(AppTab.atlas.title, systemImage: AppTab.atlas.symbol) }

            NavigationStack(path: $router.choicePath) {
                ChoiceView()
                    .navigationDestination(for: AppRoute.self) { RouteDestinationView(route: $0) }
            }
            .tag(AppTab.choice)
            .tabItem { Label(AppTab.choice.title, systemImage: AppTab.choice.symbol) }
        }
        .tint(DamingTheme.accent)
        .toolbarBackground(DamingTheme.ground, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .environment(router)
        .environment(readingProgress)
        .task {
            applyLaunchRequest()
        }
    }

    private func applyLaunchRequest() {
        let arguments = ProcessInfo.processInfo.arguments
        if let readerArgument = arguments.first(where: { $0.hasPrefix("--daming-reader=") }) {
            let episodeID = String(readerArgument.dropFirst("--daming-reader=".count))
            guard let episode = content.episode(id: episodeID) else { return }
            router.selectedTab = .episodes
            router.episodesPath = [.reader(episode.id, nil)]
            return
        }
        if let episodeArgument = arguments.first(where: { $0.hasPrefix("--daming-episode=") }) {
            let episodeID = String(episodeArgument.dropFirst("--daming-episode=".count))
            guard content.episode(id: episodeID) != nil else { return }
            router.selectedTab = .episodes
            router.episodesPath = [.episode(episodeID)]
            return
        }
        if let personArgument = arguments.first(where: { $0.hasPrefix("--daming-person=") }) {
            let personID = String(personArgument.dropFirst("--daming-person=".count))
            guard content.peopleByID[personID] != nil else { return }
            router.selectedTab = .people
            router.peoplePath = [.person(personID)]
            return
        }
        if let tabArgument = arguments.first(where: { $0.hasPrefix("--daming-tab=") }) {
            switch String(tabArgument.dropFirst("--daming-tab=".count)) {
            case "episodes": router.selectedTab = .episodes
            case "people": router.selectedTab = .people
            case "atlas": router.selectedTab = .atlas
            case "choice": router.selectedTab = .choice
            default: router.selectedTab = .home
            }
        }
    }
}

struct RouteDestinationView: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .episode(let id): EpisodeDetailView(episodeID: id)
        case .reader(let episodeID, let beatID): BeatReaderView(episodeID: episodeID, initialBeatID: beatID)
        case .person(let id): PersonDossierView(personID: id)
        case .event(let id): EventDetailView(eventID: id)
        case .chapter(let number): ChapterDetailView(chapterNumber: number)
        case .library: LibraryView()
        case .memorial(let id): MemorialDetailView(memorialID: id)
        case .work(let id): ReferenceWorkDetailView(workID: id)
        case .source(let id): SourceDetailView(sourceID: id)
        }
    }
}
