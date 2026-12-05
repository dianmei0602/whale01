import SwiftUI
import Foundation

enum DiscoverSource: String, CaseIterable, Identifiable {
    case games = "游戏"
    case grossing = "畅销"
    case steam = "Steam"
    case news = "AI科技"
    case weibo = "微博"
    case zhihu = "知乎"

    var id: String { rawValue }
}

struct DiscoverView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var navigation = AppNavigationModel.shared

    @State private var source: DiscoverSource = DiscoverView.initialSource

    @State private var games = NewsFeedViewModel(kind: .games)
    @State private var aiNews = NewsFeedViewModel(kind: .aiTech)
    @State private var translations = TranslationStore()
    @State private var appGrossing = AppRankViewModel(chart: .grossing)
    @State private var steam = SteamViewModel()
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var hotZhihu = HotListViewModel(source: .zhihu)

    @State private var sheet: SheetTarget?
    @State private var lastAutomaticRefreshAt: Date?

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

    private static let sourceKey = "gm.discover.source"

    // 允许 `-startSource steam` 直接打开某个页，方便截图与调试
    private static var initialSource: DiscoverSource {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-startSource"),
           arguments.index(after: index) < arguments.endIndex {
            switch arguments[arguments.index(after: index)] {
            case "games": return .games
            case "grossing": return .grossing
            case "steam": return .steam
            case "news": return .news
            case "weibo": return .weibo
            case "zhihu": return .zhihu
            default: return .games
            }
        }
        if let raw = UserDefaults.standard.string(forKey: sourceKey),
           let saved = DiscoverSource(rawValue: raw) {
            return saved
        }
        return .games
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.m, pinnedViews: [.sectionHeaders]) {
                    header
                        .padding(.horizontal, Space.l)
                        .id("tabTop")

                    Section {
                        content
                            .padding(.horizontal, Space.l)
                    } header: {
                        ChipBar(items: DiscoverSource.allCases, title: { $0.rawValue }, selection: $source)
                            .padding(.horizontal, Space.l)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.ultraThinMaterial)
                    }
                }
                .padding(.top, Space.s)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: navigation.reselectCount) { _, _ in
                guard navigation.selectedTab == .discover else { return }
                GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                    proxy.scrollTo("tabTop", anchor: .top)
                }
                Task { await refreshAutomaticallyIfNeeded() }
            }
            .refreshable {
                await loadCurrent(force: true)
            }
            .task {
                await loadCurrent(force: false)
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task { await refreshAutomaticallyIfNeeded() }
            }
            .onChange(of: navigation.selectedTab) { _, tab in
                guard tab == .discover else { return }
                Task { await refreshAutomaticallyIfNeeded() }
            }
            .onChange(of: source) { _, newSource in
                UserDefaults.standard.set(newSource.rawValue, forKey: Self.sourceKey)
                Task { await loadCurrent(force: false) }
            }
            .onChange(of: settings.appStoreRegion) { _, region in
                Task { await appGrossing.load(region: region, force: true) }
            }
            .onChange(of: settings.steamRegion) { _, region in
                Task { await steam.load(region: region, force: true) }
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
    }

    /// 同一页里按顺序轮换的卡片色，既有区分又不会每次重绘随机跳色
    private func cardTint(_ index: Int) -> Color {
        let palette: [Color] = [
            Theme.accent,
            Theme.accentAlt,
            Theme.deepBlue,
            Theme.journal,
            Theme.coral,
            Theme.slate
        ]
        return palette[index % palette.count]
    }

    private var header: some View {
        PageHeader(title: "发现", subtitle: "资讯、榜单和热搜") {
            HeaderIconButton(systemName: "gearshape.fill") {
                navigation.send(.present(.settings))
            }
            .accessibilityLabel("设置")
        }
    }

    // MARK: - 二级页签

    private var activeLastUpdated: Date? {
        switch source {
        case .games: return games.lastUpdated
        case .grossing: return appGrossing.lastUpdated
        case .steam: return steam.lastUpdated
        case .news: return aiNews.lastUpdated
        case .weibo: return hotWeibo.lastUpdated
        case .zhihu: return hotZhihu.lastUpdated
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
            sectionBody("最新") { newsContent(games) }
        case .grossing:
            sectionBody("畅销榜") { appContent(appGrossing) }
        case .steam:
            sectionBody("Steam") { steamContent }
        case .news:
            sectionBody("最新") { newsContent(aiNews) }
        case .weibo:
            sectionBody("微博热搜") { hotContent(hotWeibo) }
        case .zhihu:
            sectionBody("知乎热榜") { hotContent(hotZhihu) }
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
            if let error = vm.errorMessage {
                offlineNote(error)
            }
            // 第一条做头条大卡，其余两列，形成主次
            if let first = vm.items.first {
                NewsCard(item: first, store: translations, featured: true, tint: cardTint(0)) { url in
                    sheet = .reading(ReadingLink(url))
                }
            }

            MasonryGrid(
                items: Array(vm.items.dropFirst()),
                spacing: Space.m,
                weight: { max(40, $0.title.count * 2 + 30) }
            ) { index, item in
                NewsCard(item: item, store: translations, tint: cardTint(index + 1)) { url in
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
            if let error = vm.errorMessage {
                offlineNote(error)
            }
            infoLine(icon: "globe.asia.australia.fill", text: "App Store \(regionName) · 游戏类畅销榜")

            MasonryGrid(
                items: vm.items,
                spacing: Space.m,
                weight: { 90 + min(40, $0.name.count * 2) }
            ) { index, item in
                Button {
                    sheet = .app(item)
                } label: {
                    VStack(alignment: .leading, spacing: Space.s) {
                        HStack(alignment: .top) {
                            RemoteImage(url: item.artworkURL, size: 54, corner: 13)
                            Spacer(minLength: 0)
                            RankBadge(rank: item.rank)
                        }

                        Text(item.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(item.developer)
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassRow(padding: 12, tint: cardTint(index))
                }
                .buttonStyle(PressableCardStyle())
            }
        }
    }

    @ViewBuilder
    private var steamContent: some View {
        SegmentedBar(
            items: SteamCategory.allCases,
            title: { $0.rawValue },
            selection: Binding(
                get: { steam.selected },
                set: { steam.selected = $0 }
            )
        )
        .onChange(of: steam.selected) { _, _ in
            Task { await steam.load(region: settings.steamRegion, force: false) }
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
            if let error = steam.errorMessage {
                offlineNote(error)
            }
            MasonryGrid(
                items: steam.items,
                spacing: Space.m,
                weight: { 120 + min(40, $0.name.count * 2) }
            ) { index, item in
                Button {
                    if let url = URL(string: "https://store.steampowered.com/app/\(item.id)") {
                        sheet = .reading(ReadingLink(url))
                    }
                } label: {
                    VStack(alignment: .leading, spacing: Space.s) {
                        ZStack(alignment: .topLeading) {
                            RemoteWideImage(url: item.imageURL, height: 82)
                            RankBadge(rank: item.rank)
                                .padding(6)
                        }

                        Text(item.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        steamPriceCompact(item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassRow(padding: 10, tint: cardTint(index))
                }
                .buttonStyle(PressableCardStyle())
            }
        }
    }

    private func steamPriceCompact(_ item: SteamItem) -> some View {
        HStack(spacing: 5) {
            if let discount = item.discount, discount > 0 {
                Text("-\(discount)%")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.onAccent)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Theme.accentFill))
            }
            Text(Format.price(item.finalPrice, currency: item.currency))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
                .monospacedDigit()
            Spacer(minLength: 0)
        }
    }

    private func steamPrice(_ item: SteamItem) -> some View {
        HStack(spacing: 6) {
            if let discount = item.discount, discount > 0 {
                Text("-\(discount)%")
                    .font(.gmMeta.weight(.bold))
                    .foregroundStyle(Theme.onAccent)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Theme.accentFill))
                Text(Format.price(item.originalPrice, currency: item.currency))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
                    .fixedSize()
                    .strikethrough()
            }
            Text(Format.price(item.finalPrice, currency: item.currency))
                .font(.gmMeta.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
                .fixedSize()
        }
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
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
            if let error = vm.errorMessage {
                offlineNote(error)
            }
            MasonryGrid(
                items: vm.topics,
                spacing: Space.m,
                weight: { 50 + $0.title.count * 2 + ($0.detail.isEmpty ? 0 : 24) }
            ) { index, topic in
                Button {
                    if let link = topic.link { sheet = .reading(ReadingLink(link)) }
                } label: {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        HStack(spacing: 6) {
                            RankBadge(rank: topic.rank)
                            Spacer(minLength: 0)
                            if let badge = topic.badge {
                                TagPill(text: badge, color: badgeColor(badge))
                            }
                        }

                        Text(topic.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineSpacing(2)
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)

                        if !topic.detail.isEmpty {
                            Text(topic.detail)
                                .font(.caption2)
                                .foregroundStyle(Theme.tertiaryText)
                                .lineLimit(2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassRow(padding: 12, tint: cardTint(index))
                }
                .buttonStyle(PressableCardStyle())
            }
        }
    }

    private func offlineNote(_ message: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "wifi.slash")
            Text("离线内容 · \(message)")
        }
        .font(.caption2)
        .foregroundStyle(Theme.tertiaryText)
        .lineLimit(1)
    }

    private func badgeColor(_ badge: String) -> Color {
        switch badge {
        case "沸", "热": return Theme.coral
        case "新": return Theme.accentAlt
        case "升": return Theme.accentAlt
        default: return Theme.accent
        }
    }

    private var regionName: String {
        RegionOption.appStore.first(where: { $0.code == settings.appStoreRegion })?.name ?? settings.appStoreRegion
    }

    // MARK: - 数据

    private func refreshAutomaticallyIfNeeded() async {
        let now = Date()
        guard DiscoverRefreshPolicy.shouldRefresh(
            isAppActive: scenePhase == .active,
            isDiscoverSelected: navigation.selectedTab == .discover,
            lastAutomaticRefreshAt: lastAutomaticRefreshAt,
            now: now
        ) else {
            return
        }
        lastAutomaticRefreshAt = now
        await loadCurrent(force: true)
    }

    private func loadCurrent(force: Bool) async {
        switch source {
        case .games:
            await games.load(force: force)
        case .grossing:
            await appGrossing.load(region: settings.appStoreRegion, force: force)
        case .steam:
            await steam.load(region: settings.steamRegion, force: force)
        case .news:
            await aiNews.load(force: force)
        case .weibo:
            await hotWeibo.load(force: force)
        case .zhihu:
            await hotZhihu.load(force: force)
        }
    }
}

private struct NewsCard: View {
    let item: NewsItem
    let store: TranslationStore
    var featured = false
    var tint: Color = Theme.accent
    let open: (URL) -> Void

    @State private var showTranslation = false

    private var isEnglish: Bool {
        item.title.range(of: "\\p{Han}", options: .regularExpression) == nil
    }

    private var translated: String? {
        store.translation(for: item.id)
    }

    private var displayedTitle: String {
        NewsCardSemantics.displayedTitle(
            original: item.title,
            translation: translated,
            showingTranslation: showTranslation
        )
    }

    var body: some View {
        // 整卡是一个真正的 Button；翻译按钮作为 overlay 的兄弟节点，
        // 独立命中，不会顺带打开原文。
        Button {
            if let link = item.link {
                open(link)
            }
        } label: {
            cardContent
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityHint(item.link == nil ? "" : "打开原文")
        .overlay(alignment: .bottomTrailing) {
            if isEnglish {
                translateButton
                    .padding(.trailing, 14)
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(displayedTitle)
                .font(.system(size: featured ? 19 : 14, weight: featured ? .semibold : .medium))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .lineLimit(featured ? 4 : 3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 5) {
                Text(item.source)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)

                Text(Format.relative(item.publishedAt))
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if isEnglish {
                    // 给 overlay 里的翻译按钮留位，避免盖住来源/时间
                    Color.clear
                        .frame(width: 52, height: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(14)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(0.09))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.22), lineWidth: 1)
        )
        .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var translateButton: some View {
        Button {
            switch NewsCardSemantics.translateAction(
                showingTranslation: showTranslation,
                hasTranslation: translated != nil,
                isTranslating: store.isTranslating(item.id),
                didFail: store.didFail(item.id)
            ) {
            case .showOriginal:
                showTranslation = false
            case .showTranslation:
                showTranslation = true
            case .translate, .retry:
                Task {
                    await store.translate(item)
                    if translated != nil {
                        showTranslation = true
                    }
                }
            case .unavailable:
                break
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
            .foregroundStyle(store.didFail(item.id) ? Theme.warning : Theme.accentText)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill((store.didFail(item.id) ? Theme.warning : Theme.accentText).opacity(0.12)))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showTranslation ? "显示原文" : "翻译标题")
    }
}
