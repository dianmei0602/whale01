import SwiftUI

struct AppShellView: View {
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
