import SwiftUI
import Foundation

enum DiscoverSource: String, CaseIterable, Identifiable {
    case games = "游戏"
    case llm = "大模型"
    case nvidia = "Nvidia"
    case appFree = "手游免费"
    case appGrossing = "手游畅销"
    case steam = "Steam"
    case weibo = "微博"
    case zhihu = "知乎"

    var id: String { rawValue }

    var isNews: Bool {
        self == .games || self == .llm || self == .nvidia
    }
}

struct DiscoverView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.openURL) private var openURL

    @State private var source: DiscoverSource = DiscoverView.initialSource
    @State private var games = NewsFeedViewModel(kind: .games)
    @State private var llm = NewsFeedViewModel(kind: .llm)
    @State private var nvidia = NewsFeedViewModel(kind: .nvidia)
    @State private var translations = TranslationStore()
    @State private var appFree = AppRankViewModel(chart: .free)
    @State private var appGrossing = AppRankViewModel(chart: .grossing)
    @State private var steam = SteamViewModel()
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var hotZhihu = HotListViewModel(source: .zhihu)

    @State private var keywordDraft = ""
    @State private var showKeywordEditor = false
    @State private var reading: ReadingLink?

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
        case "llm": return .llm
        case "nvidia": return .nvidia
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
                    lastUpdatedLine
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
            .alert("大模型关键词", isPresented: $showKeywordEditor) {
                TextField("例如 LLM, GPT, Gemini", text: $keywordDraft)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    settings.aiKeywords = keywordDraft
                    settings.save()
                    Task { await llm.load(keywords: keywordDraft, force: true) }
                }
            } message: {
                Text("会拿去搜索 Hacker News 的相关讨论")
            }
            .sheet(item: $reading) { link in
                SafariView(url: link.url)
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: - 每个来源的附加控件

    @ViewBuilder
    private var controls: some View {
        switch source {
        case .games:
            EmptyView()

        case .llm:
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

        case .nvidia:
            infoLine(icon: "cpu", text: "英伟达相关新闻 · Hacker News")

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

    @ViewBuilder
    private var lastUpdatedLine: some View {
        if let updated = activeLastUpdated {
            Text("更新于 \(Format.relative(updated))")
                .font(.system(size: 10))
                .foregroundStyle(Theme.tertiaryText)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var activeLastUpdated: Date? {
        switch source {
        case .games: return games.lastUpdated
        case .llm: return llm.lastUpdated
        case .nvidia: return nvidia.lastUpdated
        case .appFree: return appFree.lastUpdated
        case .appGrossing: return appGrossing.lastUpdated
        case .steam: return steam.lastUpdated
        case .weibo: return hotWeibo.lastUpdated
        case .zhihu: return hotZhihu.lastUpdated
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
        case .llm:
            newsContent(llm)
        case .nvidia:
            newsContent(nvidia)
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
                NewsCard(item: item, store: translations) { url in
                    reading = ReadingLink(url)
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
        case .llm:
            await llm.load(keywords: settings.aiKeywords, force: force)
        case .nvidia:
            await nvidia.load(force: force)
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
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .lineLimit(8)
                    Text("由 DeepSeek 翻译")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.tertiaryText)
                } else {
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
                        .font(.system(size: 11, weight: .medium))
                } else {
                    Text(showTranslation ? "原文" : "翻译")
                        .font(.system(size: 11, weight: .medium))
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