import SwiftUI
import Foundation

enum DiscoverSource: String, CaseIterable, Identifiable {
    case games = "游戏"
    case ai = "AI Agent"
    case github = "GitHub"
    case appFree = "手游免费"
    case appGrossing = "手游畅销"
    case steam = "Steam"
    case weibo = "微博"
    case zhihu = "知乎"

    var id: String { rawValue }

    var isNews: Bool {
        self == .games || self == .ai
    }
}

struct DiscoverView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.openURL) private var openURL

    @State private var source: DiscoverSource = DiscoverView.initialSource
    @State private var games = NewsFeedViewModel(kind: .games)
    @State private var ai = NewsFeedViewModel(kind: .ai)
    @State private var github = GitHubViewModel()
    @State private var appFree = AppRankViewModel(chart: .free)
    @State private var appGrossing = AppRankViewModel(chart: .grossing)
    @State private var steam = SteamViewModel()
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var hotZhihu = HotListViewModel(source: .zhihu)

    @State private var keywordDraft = ""
    @State private var showKeywordEditor = false

    // 允许 `-startSource steam` 直接打开某个来源，方便截图与调试
    private static var initialSource: DiscoverSource {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-startSource"),
              arguments.index(after: index) < arguments.endIndex else {
            return .games
        }
        let raw = arguments[arguments.index(after: index)]
        switch raw {
        case "games": return .games
        case "ai": return .ai
        case "github": return .github
        case "appFree": return .appFree
        case "appGrossing": return .appGrossing
        case "steam": return .steam
        case "weibo": return .weibo
        case "zhihu": return .zhihu
        default: return .games
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    ChipBar(items: DiscoverSource.allCases, title: { $0.rawValue }, selection: $source)
                    controls
                    content
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("发现")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await loadCurrent(force: true)
            }
            .task {
                await loadCurrent(force: false)
            }
            .onChange(of: source) { _, _ in
                Task { await loadCurrent(force: false) }
            }
            .alert("AI 新闻关键词", isPresented: $showKeywordEditor) {
                TextField("例如 AI agent, MCP, agent skill", text: $keywordDraft)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    settings.aiKeywords = keywordDraft
                    settings.save()
                    Task { await ai.load(keywords: keywordDraft, force: true) }
                }
            } message: {
                Text("会拿去搜索 Hacker News 的相关讨论")
            }
        }
    }

    // MARK: - 每个来源的附加控件

    @ViewBuilder
    private var controls: some View {
        switch source {
        case .games:
            EmptyView()

        case .ai:
            HStack(spacing: Space.s) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiaryText)
                Text(settings.aiKeywords)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                Spacer()
                Button("修改") {
                    keywordDraft = settings.aiKeywords
                    showKeywordEditor = true
                }
                .font(.gmSection)
                .foregroundStyle(Theme.accentAlt)
                .buttonStyle(.plain)
            }
            .card(padding: Space.m)

        case .github:
            Picker("时间范围", selection: Binding(
                get: { settings.githubSince },
                set: { newValue in
                    settings.githubSince = newValue
                    settings.save()
                    Task { await github.load(since: newValue, force: true) }
                }
            )) {
                Text("今日").tag("daily")
                Text("本周").tag("weekly")
                Text("本月").tag("monthly")
            }
            .pickerStyle(.segmented)

        case .steam:
            Picker("分类", selection: Binding(
                get: { steam.selected },
                set: { steam.selected = $0 }
            )) {
                ForEach(SteamCategory.allCases) { category in
                    Text(category.rawValue).tag(category)
                }
            }
            .pickerStyle(.segmented)

        case .appFree, .appGrossing:
            infoLine(icon: "globe.asia.australia.fill", text: "App Store \(regionName) · 游戏类")

        case .weibo:
            infoLine(icon: "flame.fill", text: "微博实时热搜榜")

        case .zhihu:
            infoLine(icon: "flame.fill", text: "知乎热榜 · 每小时更新")
        }
    }

    private func infoLine(icon: String, text: String) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: icon)
                .font(.system(size: 11))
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
            newsContent(games)
        case .ai:
            newsContent(ai)
        case .github:
            githubContent
        case .appFree:
            appContent(appFree)
        case .appGrossing:
            appContent(appGrossing)
        case .steam:
            steamContent
        case .weibo:
            hotContent(hotWeibo)
        case .zhihu:
            hotContent(hotZhihu)
        }
    }

    @ViewBuilder
    private func newsContent(_ vm: NewsFeedViewModel) -> some View {
        if vm.isLoading && vm.items.isEmpty {
            LoadingView().card()
        } else if let error = vm.errorMessage, vm.items.isEmpty {
            ErrorCard(message: error) {
                Task { await vm.load(keywords: settings.aiKeywords, force: true) }
            }
        } else if vm.items.isEmpty {
            EmptyStateView(icon: "newspaper", title: "暂时没有内容", message: "下拉可以重新加载")
                .card()
        } else {
            ForEach(vm.items) { item in
                newsRow(item)
            }
        }
    }

    private func newsRow(_ item: NewsItem) -> some View {
        Button {
            if let link = item.link { openURL(link) }
        } label: {
            HStack(alignment: .top, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        TagPill(text: item.source, color: Theme.accentAlt)
                        Text(Format.relative(item.publishedAt))
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)
                    }

                    Text(item.title)
                        .font(.gmBody.weight(.semibold))
                        .foregroundStyle(.white)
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

                Spacer(minLength: 0)

                if let imageURL = item.imageURL {
                    RemoteImage(url: imageURL, size: 76, corner: 10)
                }
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var githubContent: some View {
        if github.isLoading && github.repos.isEmpty {
            LoadingView().card()
        } else if let error = github.errorMessage, github.repos.isEmpty {
            ErrorCard(message: error) {
                Task { await github.load(since: settings.githubSince, force: true) }
            }
        } else if github.repos.isEmpty {
            EmptyStateView(icon: "chevron.left.forwardslash.chevron.right", title: "暂时没有热门仓库")
                .card()
        } else {
            ForEach(Array(github.repos.enumerated()), id: \.element.id) { index, repo in
                Button {
                    if let url = repo.url { openURL(url) }
                } label: {
                    HStack(alignment: .top, spacing: Space.m) {
                        RankBadge(rank: index + 1)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(repo.fullName)
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if !repo.description.isEmpty {
                                Text(repo.description)
                                    .font(.gmMeta)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            HStack(spacing: Space.s) {
                                if let language = repo.language {
                                    TagPill(text: language, color: Theme.accentAlt)
                                }
                                HStack(spacing: 3) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 9))
                                    Text(repo.stars)
                                        .font(.gmMeta)
                                }
                                .foregroundStyle(Theme.tertiaryText)
                                if let today = repo.todayStars {
                                    Text("+\(today)")
                                        .font(.gmMeta.weight(.semibold))
                                        .foregroundStyle(Color(red: 0.45, green: 0.85, blue: 0.5))
                                }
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
            ForEach(vm.items) { item in
                Button {
                    if let link = item.link { openURL(link) }
                } label: {
                    HStack(spacing: Space.m) {
                        RankBadge(rank: item.rank)
                        RemoteImage(url: item.artworkURL, size: 52, corner: 12)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(.white)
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
                        openURL(url)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: Space.s) {
                        RemoteWideImage(url: item.imageURL, height: 100)
                        HStack(spacing: Space.s) {
                            RankBadge(rank: item.rank)
                            Text(item.name)
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(.white)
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
                    if let link = topic.link { openURL(link) }
                } label: {
                    HStack(alignment: .top, spacing: Space.m) {
                        RankBadge(rank: topic.rank)
                        VStack(alignment: .leading, spacing: Space.xs) {
                            HStack(alignment: .top, spacing: 6) {
                                Text(topic.title)
                                    .font(.gmBody.weight(.medium))
                                    .foregroundStyle(.white)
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
            await games.load(force: force)
        case .ai:
            await ai.load(keywords: settings.aiKeywords, force: force)
        case .github:
            await github.load(since: settings.githubSince, force: force)
        case .appFree:
            await appFree.load(region: settings.appStoreRegion, force: force)
        case .appGrossing:
            await appGrossing.load(region: settings.appStoreRegion, force: force)
        case .steam:
            await steam.load(region: settings.steamRegion, force: force)
        case .weibo:
            await hotWeibo.load(force: force)
        case .zhihu:
            await hotZhihu.load(force: force)
        }
    }
}