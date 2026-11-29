import SwiftUI
import Foundation

enum DiscoverSource: String, CaseIterable, Identifiable {
    case games = "游戏"
    case news = "新闻动态"
    case weibo = "微博"
    case zhihu = "知乎"
    case stock = "股市"

    var id: String { rawValue }
}

enum GameTab: String, CaseIterable, Identifiable {
    case feed = "资讯"
    case grossing = "畅销"
    case steam = "Steam"

    var id: String { rawValue }
}

enum NewsTab: String, CaseIterable, Identifiable {
    case auto = "汽车"
    case ai = "AI科技"

    var id: String { rawValue }
}

struct DiscoverView: View {
    @Environment(SettingsStore.self) private var settings
    @State private var router = AppRouter.shared
    @State private var showSettings = false

    @State private var source: DiscoverSource = DiscoverView.initialSource
    @State private var gameTab: GameTab = DiscoverView.initialGameTab
    @State private var newsTab: NewsTab = DiscoverView.initialNewsTab

    @State private var games = NewsFeedViewModel(kind: .games)
    @State private var autoNews = NewsFeedViewModel(kind: .autoNews)
    @State private var aiNews = NewsFeedViewModel(kind: .aiTech)
    @State private var translations = TranslationStore()
    @State private var appGrossing = AppRankViewModel(chart: .grossing)
    @State private var steam = SteamViewModel()
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var hotZhihu = HotListViewModel(source: .zhihu)

    @State private var sheet: SheetTarget?

    private enum SheetTarget: Identifiable {
        case reading(ReadingLink)
        case app(AppRankItem)

        var id: String {
            switch self {
            case .reading(let link): return "read-" + link.id
            case .app(let item): return "app-" + item.id
            }
        }
    }

    // 允许 `-startSource steam -startGame steam` 直接打开某个页，方便截图与调试
    private static var initialSource: DiscoverSource {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-startSource"),
              arguments.index(after: index) < arguments.endIndex else {
            return .games
        }
        switch arguments[arguments.index(after: index)] {
        case "games": return .games
        case "news": return .news
        case "weibo": return .weibo
        case "zhihu": return .zhihu
        case "stock": return .stock
        default: return .games
        }
    }

    private static var initialGameTab: GameTab {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startGame"),
           arguments.index(after: index) < arguments.endIndex,
           let tab = GameTab(rawValue: arguments[arguments.index(after: index)]) {
            return tab
        }
        return .feed
    }

    private static var initialNewsTab: NewsTab {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startNews"),
           arguments.index(after: index) < arguments.endIndex,
           let tab = NewsTab(rawValue: arguments[arguments.index(after: index)]) {
            return tab
        }
        return .auto
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    header
                    ChipBar(items: DiscoverSource.allCases, title: { $0.rawValue }, selection: $source)
                    content
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await loadCurrent(force: true)
            }
            .task {
                await loadCurrent(force: false)
            }
            .onChange(of: source) { _, _ in
                Task { await loadCurrent(force: false) }
            }
            .onChange(of: gameTab) { _, _ in
                Task { await loadCurrent(force: false) }
            }
            .onChange(of: newsTab) { _, _ in
                Task { await loadCurrent(force: false) }
            }
            .onAppear { applyPendingSource() }
            .onChange(of: router.pendingDiscoverSource) { _, _ in
                applyPendingSource()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(item: $sheet) { target in
                switch target {
                case .reading(let link):
                    SafariView(url: link.url)
                        .ignoresSafeArea()
                case .app(let item):
                    AppDetailView(item: item, region: settings.appStoreRegion)
                }
            }
        }
    }

    /// 从助手或别处切过来时，顺带打开指定子页（比如股市）
    private func applyPendingSource() {
        guard let pending = router.pendingDiscoverSource else { return }
        router.pendingDiscoverSource = nil
        source = pending
    }

    private var header: some View {
        PageHeader(title: "发现", subtitle: "资讯、榜单、热搜和行情") {
            HStack(spacing: Space.s) {
                subTabAccessory
                HeaderIconButton(systemName: "gearshape.fill") {
                    showSettings = true
                }
            }
        }
    }

    @ViewBuilder
    private var subTabAccessory: some View {
        switch source {
        case .games:
            Menu {
                ForEach(GameTab.allCases) { tab in
                    Button(tab.rawValue) { gameTab = tab }
                }
            } label: {
                subTabPill(gameTab.rawValue)
            }
        case .news:
            Menu {
                ForEach(NewsTab.allCases) { tab in
                    Button(tab.rawValue) { newsTab = tab }
                }
            } label: {
                subTabPill(newsTab.rawValue)
            }
        case .weibo, .zhihu, .stock:
            EmptyView()
        }
    }

    private func subTabPill(_ title: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.gmSection)
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(Theme.accent)
        .padding(.horizontal, Space.m)
        .padding(.vertical, 7)
        .background(Capsule().fill(Theme.accent.opacity(0.12)))
    }

    // MARK: - 二级页签

    private var activeLastUpdated: Date? {
        switch source {
        case .games:
            switch gameTab {
            case .feed: return games.lastUpdated
            case .grossing: return appGrossing.lastUpdated
            case .steam: return steam.lastUpdated
            }
        case .news:
            return newsTab == .auto ? autoNews.lastUpdated : aiNews.lastUpdated
        case .weibo:
            return hotWeibo.lastUpdated
        case .zhihu:
            return hotZhihu.lastUpdated
        case .stock:
            return nil
        }
    }

    private func infoLine(icon: String, text: String) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(Theme.tertiaryText)
            Text(text)
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
            Spacer()
        }
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        switch source {
        case .games:
            switch gameTab {
            case .feed:
                sectionBody("最新") { newsContent(games) }
            case .grossing:
                sectionBody("畅销榜") { appContent(appGrossing) }
            case .steam:
                sectionBody("Steam") { steamContent }
            }
        case .news:
            sectionBody("最新") { newsContent(newsTab == .auto ? autoNews : aiNews) }
        case .weibo:
            sectionBody("微博热搜") { hotContent(hotWeibo) }
        case .zhihu:
            sectionBody("知乎热榜") { hotContent(hotZhihu) }
        case .stock:
            StockView()
        }
    }

    private func sectionBody<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        SectionBox(title, note: activeLastUpdated.map { Format.relative($0) }) {
            content()
        }
    }

    @ViewBuilder
    private func newsContent(_ vm: NewsFeedViewModel) -> some View {
        if vm.isLoading && vm.items.isEmpty {
            LoadingView().card()
        } else if let error = vm.errorMessage, vm.items.isEmpty {
            ErrorCard(message: error) {
                Task { await vm.load(force: true) }
            }
        } else if vm.items.isEmpty {
            EmptyStateView(icon: "newspaper", title: "暂时没有内容", message: "下拉可以重新加载")
                .card()
        } else {
            ForEach(vm.items) { item in
                NewsCard(item: item, store: translations) { url in
                    sheet = .reading(ReadingLink(url))
                }
            }
        }
    }

    @ViewBuilder
    private func appContent(_ vm: AppRankViewModel) -> some View {
        if vm.isLoading && vm.items.isEmpty {
            LoadingView().card()
        } else if let error = vm.errorMessage, vm.items.isEmpty {
            ErrorCard(message: error) {
                Task { await vm.load(region: settings.appStoreRegion, force: true) }
            }
        } else if vm.items.isEmpty {
            EmptyStateView(icon: "app.badge", title: "暂时没有榜单数据")
                .card()
        } else {
            infoLine(icon: "globe.asia.australia.fill", text: "App Store \(regionName) · 游戏类畅销榜")

            ForEach(vm.items) { item in
                Button {
                    sheet = .app(item)
                } label: {
                    HStack(spacing: Space.m) {
                        RankBadge(rank: item.rank)
                        RemoteImage(url: item.artworkURL, size: 52, corner: 12)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(item.developer)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.tertiaryText)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .card(padding: Space.m)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var steamContent: some View {
        Picker("分类", selection: Binding(
            get: { steam.selected },
            set: { steam.selected = $0 }
        )) {
            ForEach(SteamCategory.allCases) { category in
                Text(category.rawValue).tag(category)
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: steam.selected) { _, _ in
            Task { await steam.load(region: settings.steamRegion, force: true) }
        }

        if steam.isLoading && steam.items.isEmpty {
            LoadingView().card()
        } else if let error = steam.errorMessage, steam.items.isEmpty {
            ErrorCard(message: error) {
                Task { await steam.load(region: settings.steamRegion, force: true) }
            }
        } else if steam.items.isEmpty {
            EmptyStateView(icon: "gamecontroller", title: "这个分类暂时没有数据")
                .card()
        } else {
            ForEach(steam.items) { item in
                Button {
                    if let url = URL(string: "https://store.steampowered.com/app/\(item.id)") {
                        sheet = .reading(ReadingLink(url))
                    }
                } label: {
                    VStack(alignment: .leading, spacing: Space.s) {
                        RemoteWideImage(url: item.imageURL, height: 100)
                        HStack(spacing: Space.s) {
                            RankBadge(rank: item.rank)
                            Text(item.name)
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: Space.xs)
                            steamPrice(item)
                        }
                    }
                    .card(padding: Space.m)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func steamPrice(_ item: SteamItem) -> some View {
        HStack(spacing: 6) {
            if let discount = item.discount, discount > 0 {
                Text("-\(discount)%")
                    .font(.gmMeta.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.30, green: 0.62, blue: 0.20)))
                Text(Format.price(item.originalPrice, currency: item.currency))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                    .strikethrough()
            }
            Text(Format.price(item.finalPrice, currency: item.currency))
                .font(.gmMeta.weight(.semibold))
                .foregroundStyle(Theme.accentAlt)
        }
    }

    @ViewBuilder
    private func hotContent(_ vm: HotListViewModel) -> some View {
        if vm.isLoading && vm.topics.isEmpty {
            LoadingView().card()
        } else if let error = vm.errorMessage, vm.topics.isEmpty {
            ErrorCard(message: error) {
                Task { await vm.load(force: true) }
            }
        } else if vm.topics.isEmpty {
            EmptyStateView(icon: "flame", title: "暂时没有热搜")
                .card()
        } else {
            ForEach(vm.topics) { topic in
                Button {
                    if let link = topic.link { sheet = .reading(ReadingLink(link)) }
                } label: {
                    HStack(alignment: .top, spacing: Space.m) {
                        RankBadge(rank: topic.rank)
                        VStack(alignment: .leading, spacing: Space.xs) {
                            HStack(alignment: .top, spacing: 6) {
                                Text(topic.title)
                                    .font(.gmBody.weight(.medium))
                                    .foregroundStyle(Theme.textPrimary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                                if let badge = topic.badge {
                                    TagPill(text: badge, color: badgeColor(badge))
                                }
                            }
                            if !topic.detail.isEmpty {
                                Text(topic.detail)
                                    .font(.gmMeta)
                                    .foregroundStyle(Theme.tertiaryText)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .card(padding: Space.m)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func badgeColor(_ badge: String) -> Color {
        switch badge {
        case "沸", "热": return Color(red: 1.0, green: 0.42, blue: 0.35)
        case "新": return Color(red: 0.36, green: 0.72, blue: 1.0)
        case "升": return Color(red: 0.45, green: 0.85, blue: 0.5)
        default: return Theme.accent
        }
    }

    private var regionName: String {
        RegionOption.appStore.first(where: { $0.code == settings.appStoreRegion })?.name ?? settings.appStoreRegion
    }

    // MARK: - 数据

    private func loadCurrent(force: Bool) async {
        switch source {
        case .games:
            switch gameTab {
            case .feed:
                await games.load(force: force)
            case .grossing:
                await appGrossing.load(region: settings.appStoreRegion, force: force)
            case .steam:
                await steam.load(region: settings.steamRegion, force: force)
            }
        case .news:
            switch newsTab {
            case .auto:
                await autoNews.load(force: force)
            case .ai:
                await aiNews.load(force: force)
            }
        case .weibo:
            await hotWeibo.load(force: force)
        case .zhihu:
            await hotZhihu.load(force: force)
        case .stock:
            break
        }
    }
}

private struct NewsCard: View {
    let item: NewsItem
    let store: TranslationStore
    let open: (URL) -> Void

    @State private var showTranslation = false

    private var isEnglish: Bool {
        item.title.range(of: "\\p{Han}", options: .regularExpression) == nil
    }

    private var translated: String? {
        store.translation(for: item.id)
    }

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    TagPill(text: item.source, color: Theme.accentAlt)
                    Text(Format.relative(item.publishedAt))
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                    Spacer(minLength: Space.xs)
                    if isEnglish {
                        translateButton
                    }
                }

                if showTranslation, let translated {
                    Text(translated)
                        .font(.gmBody.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(8)
                    Text("由 DeepSeek 翻译")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                } else {
                    Text(item.title)
                        .font(.gmBody.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if !item.summary.isEmpty {
                        Text(item.summary)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }
                }
            }

            Spacer(minLength: 0)

            if let imageURL = item.imageURL {
                RemoteImage(url: imageURL, size: 76, corner: 10)
            }
        }
        .card()
        .contentShape(Rectangle())
        .onTapGesture {
            if let link = item.link {
                open(link)
            }
        }
    }

    private var translateButton: some View {
        Button {
            if showTranslation {
                showTranslation = false
            } else if translated != nil {
                showTranslation = true
            } else {
                Task {
                    await store.translate(item)
                    if translated != nil {
                        showTranslation = true
                    }
                }
            }
        } label: {
            Group {
                if store.isTranslating(item.id) {
                    ProgressView()
                        .controlSize(.mini)
                } else if store.didFail(item.id) {
                    Text("重试")
                        .font(.system(.caption).weight(.medium))
                } else {
                    Text(showTranslation ? "原文" : "翻译")
                        .font(.system(.caption).weight(.medium))
                }
            }
            .foregroundStyle(store.didFail(item.id) ? Color.orange : Theme.accentAlt)
            .padding(.horizontal, Space.s)
            .padding(.vertical, 3)
            .background(Capsule().fill((store.didFail(item.id) ? Color.orange : Theme.accentAlt).opacity(0.14)))
        }
        .buttonStyle(.plain)
    }
}
