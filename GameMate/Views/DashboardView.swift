import SwiftUI
import UIKit
import Foundation

struct DashboardView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(AudioPlayerService.self) private var player

    private enum SheetTarget: String, Identifiable {
        case settings
        case player
        case weather

        var id: String { rawValue }
    }

    @StateObject private var location = LocationProvider()
    @State private var weather = WeatherViewModel()
    @State private var steam = SteamViewModel()
    @State private var news = NewsFeedViewModel(kind: .games)
    @State private var hotWeibo = HotListViewModel(source: .weibo)
    @State private var indexQuotes: [StockQuote] = []
    @State private var reading: ReadingLink?
    @State private var sheet: SheetTarget? = ProcessInfo.processInfo.arguments.contains("-openPlayer") ? .player : nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    header
                    weatherCard
                    marketStrip
                    musicCard
                    todoSection
                    highlightSection
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.xs)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .refreshable {
                await refreshAll()
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $sheet) { target in
                switch target {
                case .settings:
                    SettingsView()
                case .player:
                    MusicView()
                case .weather:
                    if let snapshot = weather.snapshot {
                        WeatherDetailView(
                            snapshot: snapshot,
                            placeName: weather.placeName.isEmpty ? settings.place.name : weather.placeName
                        )
                    }
                }
            }
            .sheet(item: $reading) { link in
                SafariView(url: link.url)
                    .ignoresSafeArea()
            }
        }
        .task {
            await refreshAll()
        }
        .onChange(of: settings.place) { _, newPlace in
            Task { await weather.load(place: newPlace) }
        }
        .onChange(of: settings.steamRegion) { _, newRegion in
            // 在设置里改了区域，首页那条 Steam 速览要跟着换
            Task { await steam.load(region: newRegion, force: true) }
        }
        .onChange(of: location.location) { _, newLocation in
            guard let newLocation else { return }
            Task {
                await weather.load(
                    latitude: newLocation.coordinate.latitude,
                    longitude: newLocation.coordinate.longitude,
                    placeName: "当前位置"
                )
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        PageHeader(title: "奋斗的年轻人", subtitle: Format.todayTitle()) {
            headerButton(icon: "music.note") { sheet = .player }
            headerButton(icon: "gearshape.fill") { sheet = .settings }
        }
    }

    private func headerButton(icon: String, action: @escaping () -> Void) -> some View {
        HeaderIconButton(systemName: icon, action: action)
    }

    // MARK: - 音乐

    private var musicCard: some View {
        HStack(spacing: Space.m) {
            Button {
                sheet = .player
            } label: {
                HStack(spacing: Space.m) {
                    musicArtwork
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.source == .none ? "听点什么" : (player.title.isEmpty ? "正在播放" : player.title))
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(player.source == .none ? "打开播放器，选专辑或导入音频" : player.subtitle)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                if player.source == .none {
                    sheet = .player
                } else {
                    player.togglePlayPause()
                }
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accent))
            }
            .buttonStyle(.plain)
        }
        .card(padding: Space.m)
    }

    @ViewBuilder
    private var musicArtwork: some View {
        if let image = player.artwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            ZStack {
                Theme.gradient
                Image(systemName: "music.note")
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - 天气

    private var weatherCard: some View {
        Button {
            if weather.snapshot != nil { sheet = .weather }
        } label: {
            HStack(alignment: .center, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 10))
                        Text(weather.placeName.isEmpty ? settings.place.name : weather.placeName)
                            .font(.gmMeta.weight(.semibold))
                    }
                    .foregroundStyle(.white.opacity(0.85))

                    if let snapshot = weather.snapshot {
                        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                            Text("\(Int(snapshot.current.temperature.rounded()))°")
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(WeatherCode.describe(snapshot.current.code))
                                .font(.gmTitle)
                                .foregroundStyle(.white.opacity(0.95))
                            if let today = snapshot.daily.first {
                                Text("\(Int(today.low.rounded()))° / \(Int(today.high.rounded()))°")
                                    .font(.gmMeta)
                                    .foregroundStyle(.white.opacity(0.75))
                            }
                        }

                        Text(weatherMetaLine(snapshot))
                            .font(.gmMeta)
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    } else if weather.isLoading {
                        ProgressView()
                            .tint(.white)
                            .padding(.vertical, Space.s)
                    } else {
                        Text(weather.errorMessage ?? "天气加载失败")
                            .font(.gmMeta)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }

                Spacer(minLength: Space.s)

                if let snapshot = weather.snapshot {
                    Image(systemName: WeatherCode.symbol(snapshot.current.code, isDay: snapshot.current.isDay))
                        .font(.system(size: 38))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.white)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(Space.l)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.cardGradient)
            )
        }
        .buttonStyle(.plain)
    }

    private func weatherMetaLine(_ snapshot: WeatherSnapshot) -> String {
        var parts: [String] = ["体感 \(Int(snapshot.current.apparent.rounded()))°"]
        if let direction = snapshot.current.windDirection {
            parts.append("\(WindScale.direction(direction)) \(WindScale.force(snapshot.current.wind)) 级")
        } else {
            parts.append("风速 \(Int(snapshot.current.wind.rounded())) km/h")
        }
        if let air = snapshot.airQuality {
            parts.append("空气 \(air.aqi) \(air.shortLevel)")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 行情

    @ViewBuilder
    private var marketStrip: some View {
        if !indexQuotes.isEmpty {
            HStack(spacing: 0) {
                ForEach(Array(indexQuotes.prefix(3).enumerated()), id: \.element.id) { index, quote in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(quote.name)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                        Text(quote.percentText)
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(GainColor.of(quote.change))
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if index < min(indexQuotes.count, 3) - 1 {
                        Rectangle()
                            .fill(Theme.stroke.opacity(0.5))
                            .frame(width: 1, height: 30)
                            .padding(.horizontal, Space.s)
                    }
                }
            }
            .card(padding: Space.m)
        }
    }

    // MARK: - 待办

    private var todoSection: some View {
        SectionBox("稍后要做", note: todos.active.isEmpty ? nil : "\(todos.active.count) 项") {
            if todos.active.isEmpty {
                GroupCard {
                    GroupRow(showDivider: false) {
                        HStack(spacing: Space.s) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(Theme.accentAlt)
                            Text("暂无待办，安心打游戏")
                                .font(.gmBody)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                }
            } else {
                let visible = Array(todos.active.prefix(3))
                GroupCard {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                        GroupRow(showDivider: index < visible.count - 1) {
                            Button {
                                withAnimation(.snappy) {
                                    todos.toggle(item)
                                }
                            } label: {
                                HStack(spacing: Space.m) {
                                    Image(systemName: "circle")
                                        .font(.system(size: 15))
                                        .foregroundStyle(item.priority.color)
                                    Text(item.title)
                                        .font(.gmBody)
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: Space.s)
                                    if let due = item.dueDate {
                                        Text(Format.relative(due))
                                            .font(.gmMeta)
                                            .foregroundStyle(item.isOverdue ? Color.orange : Theme.tertiaryText)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 速览

    private var highlightSection: some View {
        SectionBox("你可能想看") {
            let rows = highlightRows

            if rows.isEmpty {
                GroupCard {
                    GroupRow(showDivider: false) {
                        HStack(spacing: Space.s) {
                            Text(highlightFailed ? "内容加载失败" : "数据加载中…")
                                .font(.gmBody)
                                .foregroundStyle(Theme.tertiaryText)
                            Spacer()
                            if highlightFailed {
                                Button("重试") {
                                    Task { await refreshAll() }
                                }
                                .font(.gmSection)
                                .foregroundStyle(Theme.accentAlt)
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            } else {
                GroupCard {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        GroupRow(showDivider: index < rows.count - 1) {
                            Button {
                                if let link = row.link { reading = ReadingLink(link) }
                            } label: {
                                HStack(spacing: Space.m) {
                                    Image(systemName: row.icon)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(row.tint)
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(row.tint.opacity(0.14)))
                                    Text(row.title)
                                        .font(.gmBody.weight(.medium))
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: Space.s)
                                    Text(row.detail)
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.secondaryText)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private struct HighlightRow {
        let icon: String
        let tint: Color
        let title: String
        let detail: String
        let link: URL?
    }

    private var highlightFailed: Bool {
        news.errorMessage != nil && hotWeibo.errorMessage != nil && steam.errorMessage != nil
    }

    private var highlightRows: [HighlightRow] {
        var rows: [HighlightRow] = []

        if let first = news.items.first {
            rows.append(
                HighlightRow(
                    icon: "newspaper.fill",
                    tint: Theme.accentAlt,
                    title: first.title,
                    detail: first.source,
                    link: first.link
                )
            )
        }

        if let topic = hotWeibo.topics.first {
            rows.append(
                HighlightRow(
                    icon: "flame.fill",
                    tint: Color(red: 1.0, green: 0.42, blue: 0.35),
                    title: topic.title,
                    detail: "微博热搜 第 \(topic.rank) 名",
                    link: topic.link
                )
            )
        }

        if let game = steam.sections[.topSellers]?.first {
            rows.append(
                HighlightRow(
                    icon: "flame.fill",
                    tint: Color(red: 1.0, green: 0.55, blue: 0.3),
                    title: game.name,
                    detail: "Steam 第 \(game.rank) 名",
                    link: URL(string: "https://store.steampowered.com/app/\(game.id)")
                )
            )
        }

        return rows
    }

    // MARK: - 数据

    private func refreshAll() async {
        if settings.useCurrentLocation {
            location.request()
        }
        let weatherTask = Task { await weather.load(place: settings.place) }
        let steamTask = Task { await steam.load(region: settings.steamRegion) }
        let newsTask = Task { await news.load() }
        let hotTask = Task { await hotWeibo.load() }
        let indexTask = Task { @MainActor in
            indexQuotes = (try? await StockService.quotes(for: StockService.indexCodes)) ?? []
        }
        _ = await weatherTask.value
        _ = await steamTask.value
        _ = await newsTask.value
        _ = await hotTask.value
        _ = await indexTask.value
    }
}