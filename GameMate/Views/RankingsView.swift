import SwiftUI
import Foundation

struct RankingsView: View {
    enum RankTab: String, CaseIterable, Identifiable {
        case github = "GitHub"
        case appFree = "手游免费"
        case appGrossing = "手游畅销"
        case steam = "Steam"
        case weibo = "微博热搜"
        case zhihu = "知乎热榜"

        var id: String { rawValue }
    }

    @Environment(SettingsStore.self) private var settings
    @Environment(\.openURL) private var openURL

    @State private var tab: RankTab = RankingsView.initialTab
    @State private var github = GitHubViewModel()
    @State private var appFree = AppRankViewModel(chart: .free)
    @State private var appGrossing = AppRankViewModel(chart: .grossing)
    @State private var steam = SteamViewModel()
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var hotZhihu = HotListViewModel(source: .zhihu)

    // 允许 `-startRank steam` 直接打开某个子榜单，方便截图与调试
    private static var initialTab: RankTab {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-startRank"),
              arguments.index(after: index) < arguments.endIndex else {
            return .github
        }
        switch arguments[arguments.index(after: index)] {
        case "github": return .github
        case "appFree": return .appFree
        case "appGrossing": return .appGrossing
        case "steam": return .steam
        case "weibo": return .weibo
        case "zhihu": return .zhihu
        default: return .github
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    chipBar
                    extraControls
                    content
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("榜单")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await loadCurrent(force: true)
            }
            .task {
                await loadCurrent(force: false)
            }
            .onChange(of: tab) { _, _ in
                Task { await loadCurrent(force: false) }
            }
        }
    }

    private var chipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(RankTab.allCases) { item in
                    Button {
                        withAnimation(.snappy) {
                            tab = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(tab == item ? Theme.accent : Theme.cardHigh)
                            )
                            .foregroundStyle(tab == item ? Color.white : Theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var extraControls: some View {
        switch tab {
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
            HStack(spacing: 6) {
                Image(systemName: "globe.asia.australia.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiaryText)
                Text("App Store \(regionName) · 游戏类")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
            }

        case .weibo, .zhihu:
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiaryText)
                Text(tab == .weibo ? "微博实时热搜榜" : "知乎热榜 · 每小时更新")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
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
    private var githubContent: some View {
        if github.isLoading && github.repos.isEmpty {
            LoadingView().card()
        } else if let error = github.errorMessage, github.repos.isEmpty {
            ErrorCard(message: error) {
                Task { await github.load(since: settings.githubSince, force: true) }
            }
        } else {
            ForEach(Array(github.repos.enumerated()), id: \.element.id) { index, repo in
                Button {
                    if let url = repo.url { openURL(url) }
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        RankBadge(rank: index + 1)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(repo.fullName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if !repo.description.isEmpty {
                                Text(repo.description)
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            HStack(spacing: 8) {
                                if let language = repo.language {
                                    TagPill(text: language, color: Theme.accentAlt)
                                }
                                HStack(spacing: 3) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 9))
                                    Text(repo.stars)
                                        .font(.caption2)
                                }
                                .foregroundStyle(Theme.tertiaryText)
                                if let today = repo.todayStars {
                                    Text("+\(today)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Color(red: 0.45, green: 0.85, blue: 0.5))
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .card(padding: 14)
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
        } else {
            ForEach(vm.items) { item in
                Button {
                    if let link = item.link { openURL(link) }
                } label: {
                    HStack(spacing: 12) {
                        RankBadge(rank: item.rank)
                        RemoteImage(url: item.artworkURL, size: 52, corner: 12)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(item.developer)
                                .font(.caption2)
                                .foregroundStyle(Theme.tertiaryText)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .card(padding: 12)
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
                    VStack(alignment: .leading, spacing: 10) {
                        RemoteWideImage(url: item.imageURL, height: 100)
                        HStack(spacing: 8) {
                            RankBadge(rank: item.rank)
                            Text(item.name)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            steamPrice(item)
                        }
                    }
                    .card(padding: 12)
                }
                .buttonStyle(.plain)
            }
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
                    HStack(alignment: .top, spacing: 10) {
                        RankBadge(rank: topic.rank)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .top, spacing: 6) {
                                Text(topic.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                                if let badge = topic.badge {
                                    TagPill(text: badge, color: badgeColor(badge))
                                }
                            }
                            if !topic.detail.isEmpty {
                                Text(topic.detail)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.tertiaryText)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .card(padding: 14)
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

    private func steamPrice(_ item: SteamItem) -> some View {
        HStack(spacing: 6) {
            if let discount = item.discount, discount > 0 {
                Text("-\(discount)%")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.30, green: 0.62, blue: 0.20)))
                Text(Format.price(item.originalPrice, currency: item.currency))
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .strikethrough()
            }
            Text(Format.price(item.finalPrice, currency: item.currency))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accentAlt)
        }
    }

    private var regionName: String {
        RegionOption.appStore.first(where: { $0.code == settings.appStoreRegion })?.name ?? settings.appStoreRegion
    }

    private func loadCurrent(force: Bool) async {
        switch tab {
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