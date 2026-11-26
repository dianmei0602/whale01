import SwiftUI

struct DashboardView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(AudioPlayerService.self) private var player

    @StateObject private var location = LocationProvider()
    @State private var weather = WeatherViewModel()
    @State private var steam = SteamViewModel()
    @State private var news = NewsFeedViewModel(kind: .games)
    @State private var github = GitHubViewModel()
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    weatherCard
                    todoCard
                    highlightCard
                    if player.source != .none {
                        playerCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
        .task {
            await refreshAll()
        }
        .onChange(of: settings.place) { _, newPlace in
            Task { await weather.load(place: newPlace) }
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
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Format.todayTitle())
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                Text("今天玩点什么")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.cardHigh))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    // MARK: - 天气

    private var weatherCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "location.fill")
                    .font(.system(size: 10))
                Text(weather.placeName.isEmpty ? settings.place.name : weather.placeName)
                    .font(.caption.weight(.semibold))
                Spacer()
                Button {
                    location.request()
                } label: {
                    Image(systemName: "location.circle")
                        .font(.system(size: 15))
                }
                .buttonStyle(.plain)
                Button {
                    Task { await weather.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white.opacity(0.9))

            if let snapshot = weather.snapshot {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(Int(snapshot.current.temperature.rounded()))°")
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(WeatherCode.describe(snapshot.current.code))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: WeatherCode.symbol(snapshot.current.code, isDay: snapshot.current.isDay))
                        .font(.system(size: 42))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.white)
                }

                statBar(snapshot)

                Rectangle()
                    .fill(Color.white.opacity(0.16))
                    .frame(height: 1)

                HStack(spacing: 0) {
                    ForEach(Array(snapshot.daily.prefix(5))) { day in
                        VStack(spacing: 5) {
                            Text(Format.weekdayLabel(day.day))
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.85))
                            Image(systemName: WeatherCode.symbol(day.code, isDay: true))
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.9))
                            Text("\(Int(day.high.rounded()))°")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("\(Int(day.low.rounded()))°")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            } else if weather.isLoading {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                VStack(spacing: 10) {
                    Text(weather.errorMessage ?? "天气加载失败")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                    Button("重新加载") {
                        Task { await weather.refresh() }
                    }
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white.opacity(0.18)))
                    .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            }

            if let message = location.errorMessage, weather.snapshot == nil {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Theme.cardGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private func statBar(_ snapshot: WeatherSnapshot) -> some View {
        HStack(spacing: 0) {
            statItem(title: "体感", value: "\(Int(snapshot.current.apparent.rounded()))°")
            statItem(title: "湿度", value: "\(Int(snapshot.current.humidity.rounded()))%")
            if let direction = snapshot.current.windDirection {
                statItem(
                    title: "风向",
                    value: "\(WindScale.direction(direction)) \(WindScale.force(snapshot.current.wind))级"
                )
            } else {
                statItem(title: "风速", value: "\(Int(snapshot.current.wind.rounded())) km/h")
            }
            if let air = snapshot.airQuality {
                statItem(
                    title: "空气",
                    value: "\(air.aqi) \(air.shortLevel)",
                    tint: aqiColor(air.aqi)
                )
            } else {
                statItem(title: "空气", value: "--")
            }
        }
        .padding(.vertical, 2)
    }

    private func statItem(title: String, value: String, tint: Color = .white) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.6))
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }

    private func aqiColor(_ aqi: Int) -> Color {
        switch aqi {
        case ..<51: return Color(red: 0.45, green: 0.90, blue: 0.55)
        case 51...100: return Color(red: 0.95, green: 0.87, blue: 0.35)
        case 101...150: return Color(red: 1.00, green: 0.68, blue: 0.30)
        case 151...200: return Color(red: 1.00, green: 0.45, blue: 0.40)
        case 201...300: return Color(red: 0.85, green: 0.45, blue: 0.85)
        default: return Color(red: 0.90, green: 0.35, blue: 0.45)
        }
    }

    // MARK: - 待办

    private var todoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("今日待办")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("\(todos.active.count) 项未完成")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
            }

            if todos.active.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Theme.accentAlt)
                    Text("全部清空，可以安心打游戏了")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
                .padding(.vertical, 4)
            } else {
                ForEach(Array(todos.active.prefix(4))) { item in
                    Button {
                        withAnimation(.snappy) {
                            todos.toggle(item)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "circle")
                                .font(.system(size: 15))
                                .foregroundStyle(item.priority.color)
                            Text(item.title)
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            if let due = item.dueDate {
                                Text(Format.relative(due))
                                    .font(.caption2)
                                    .foregroundStyle(item.isOverdue ? Color.orange : Theme.tertiaryText)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    // MARK: - 速览

    private var highlightCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("今日速览")
                .font(.headline)
                .foregroundStyle(.white)

            if let first = news.items.first {
                highlightRow(
                    icon: "newspaper.fill",
                    tint: Theme.accentAlt,
                    title: first.title,
                    detail: first.source
                )
            }

            if let repo = github.repos.first {
                highlightRow(
                    icon: "chevron.left.forwardslash.chevron.right",
                    tint: Color(red: 0.45, green: 0.85, blue: 0.5),
                    title: repo.fullName,
                    detail: repo.todayStars.map { "GitHub · \($0) stars today" } ?? "GitHub Trending"
                )
            }

            if let game = steam.sections[.topSellers]?.first {
                highlightRow(
                    icon: "flame.fill",
                    tint: Color(red: 1.0, green: 0.55, blue: 0.3),
                    title: game.name,
                    detail: "Steam 畅销榜第 \(game.rank) 名"
                )
            }

            if news.items.isEmpty && github.repos.isEmpty && steam.sections.isEmpty {
                Text("数据加载中，稍等片刻…")
                    .font(.footnote)
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func highlightRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 正在播放

    private var playerCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.accentAlt)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Theme.accentAlt.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(player.title.isEmpty ? "正在播放" : player.title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(player.subtitle)
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.accent))
            }
            .buttonStyle(.plain)
        }
        .card(padding: 14)
    }

    // MARK: - 数据

    private func refreshAll() async {
        if settings.useCurrentLocation {
            location.request()
        }
        let weatherTask = Task { await weather.load(place: settings.place) }
        let steamTask = Task { await steam.load(region: settings.steamRegion) }
        let newsTask = Task { await news.load() }
        let githubTask = Task { await github.load(since: settings.githubSince) }
        _ = await weatherTask.value
        _ = await steamTask.value
        _ = await newsTask.value
        _ = await githubTask.value
    }
}