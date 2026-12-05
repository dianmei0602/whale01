import SwiftUI
import UIKit
import Foundation

struct DashboardView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(StockStore.self) private var stock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private enum SheetTarget: String, Identifiable {
        case player
        case weather
        case library

        var id: String { rawValue }
    }

    @State private var navigation = AppNavigationModel.shared
    @StateObject private var location = LocationProvider()
    @State private var weather = WeatherViewModel()
    @State private var watchQuotes: [StockQuote] = []
    @State private var scheduled = ScheduledTaskStore.shared
    @State private var watchTrends: [String: [Double]] = [:]
    @State private var quoteError: String?
    @State private var sheet: SheetTarget? = ProcessInfo.processInfo.arguments.contains("-openPlayer") ? .player : nil

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    header
                        .id("tabTop")
                    proactiveCard
                    weatherCard
                    stockCard
                    MusicCardView { sheet = .player }
                    dailySection
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.xs)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .refreshable { await refreshAll() }
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: navigation.reselectCount) { _, _ in
                guard navigation.selectedTab == .home else { return }
                GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                    proxy.scrollTo("tabTop", anchor: .top)
                }
            }
            .sheet(item: $sheet) { target in
                switch target {
                case .player:
                    MusicView()
                case .library:
                    QuoteLibraryView()
                case .weather:
                    if let snapshot = weather.snapshot {
                        WeatherDetailView(
                            snapshot: snapshot,
                            placeName: weather.placeName.isEmpty ? settings.place.name : weather.placeName
                        )
                    }
                }
            }
            }
        }
        .task {
            await refreshAll()
        }
        .onChange(of: navigation.selectedTab) { _, tab in
            guard tab == .home else { return }
            Task { await refreshWeatherForVisibleSurface() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await refreshWeatherForVisibleSurface() }
        }
        .onChange(of: stock.codes) { _, _ in
            Task { await loadWatchQuotes() }
        }
        .onChange(of: settings.place) { _, newPlace in
            Task { await weather.load(place: newPlace) }
        }
        .onChange(of: settings.useCurrentLocation) { _, enabled in
            if !enabled {
                Task { await weather.load(place: settings.place) }
            } else {
                Task { await refreshWeatherForVisibleSurface() }
            }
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
        .onChange(of: location.errorMessage) { _, message in
            guard let message, settings.useCurrentLocation else { return }
            handleLocationFailure(message)
        }
    }

    // MARK: - 顶部

    private var header: some View {
        PageHeader(title: "奋斗的年轻人", subtitle: Format.todayTitle()) {
            HStack(spacing: Space.s) {
                if VolcanoConfig.isConfigured || AssistantViewModel.currentAPIKey != nil {
                    HeaderIconButton(systemName: "phone.fill") {
                        navigation.requestCall()
                    }
                    .accessibilityLabel("和鲸鱼实时通话")
                }

                HeaderIconButton(systemName: "gearshape.fill") {
                    navigation.send(.present(.settings))
                }
                .accessibilityLabel("设置")
            }
        }
    }

    // MARK: - 主动消息

    @ViewBuilder
    private var proactiveCard: some View {
        let items = ProactiveMessages.items(settings: settings, tasks: scheduled.tasks)
        if !items.isEmpty {
            let visible = Array(items.prefix(3))
            SectionBox(
                "主动消息",
                note: "\(items.count) 条 · 最近 \(ProactiveMessages.timeText(items[0].nextRun))",
                actionTitle: "管理",
                action: { navigation.send(.present(.proactive)) }
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: Space.s) {
                            Image(systemName: item.kind.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(Theme.accent.opacity(0.10)))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.gmBody)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                Text(item.detail)
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: Space.s)

                            Text(ProactiveMessages.timeText(item.nextRun))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .padding(.vertical, 7)

                        if index < visible.count - 1 {
                            Divider().overlay(Theme.stroke)
                        }
                    }
                }
            }
            .card(padding: Space.m, tint: Theme.accentAlt)
        }
    }

    // MARK: - 天气

    /// 三块主卡按含义分色：天气冷蓝、自选股钢蓝、音乐天青
    private var weatherSurface: LinearGradient {
        LinearGradient(
            colors: [Theme.surfaceWeatherTop, Theme.surfaceWeatherBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var stockSurface: LinearGradient {
        LinearGradient(
            colors: [Theme.surfaceStockTop, Theme.surfaceStockBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var weatherCard: some View {
        Button {
            handleWeatherCardTap()
        } label: {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: 5) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 10))
                    Text(weatherLocationName)
                        .font(.gmMeta.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryText)
                }
                .foregroundStyle(Theme.secondaryText)

                HStack(alignment: .center, spacing: Space.m) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let snapshot = weather.snapshot {
                            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                                Text("\(Int(snapshot.current.temperature.rounded()))°")
                                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Theme.textPrimary)
                                    .monospacedDigit()
                                Text(WeatherCode.describe(snapshot.current.code))
                                    .font(.gmTitle)
                                    .foregroundStyle(Theme.textPrimary)
                                if let today = snapshot.daily.first {
                                    Text("\(Int(today.low.rounded()))° / \(Int(today.high.rounded()))°")
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.tertiaryText)
                                        .monospacedDigit()
                                }
                            }

                            Text(weatherMetaLine(snapshot))
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        } else if weather.isLoading || location.isRequesting {
                            ProgressView()
                                .tint(Theme.accent)
                                .padding(.vertical, Space.s)
                        } else {
                            Text(weatherMessage)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }

                    Spacer(minLength: 0)

                    if let snapshot = weather.snapshot {
                        Image(systemName: WeatherCode.symbol(snapshot.current.code, isDay: snapshot.current.isDay))
                            .font(.system(size: 46, weight: .light))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(WeatherCode.tint(snapshot.current.code))
                    }
                }
            }
            .padding(Space.l)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(weatherSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 4)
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

    // MARK: - 自选股

    @ViewBuilder
    private var stockCard: some View {
        Button {
            navigation.send(.present(.stock(code: nil)))
        } label: {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: Space.s) {
                    Text("自选股")
                        .font(.gmSection)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Text("行情 · 财经新闻")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryText)
                }

                if stock.codes.isEmpty {
                    Text("还没有自选股，点这里添加")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.vertical, Space.s)
                } else if watchQuotes.isEmpty {
                    if let quoteError {
                        Text(quoteError)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.warning)
                    } else {
                        ProgressView()
                            .tint(Theme.accent)
                            .padding(.vertical, Space.s)
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(watchQuotes.enumerated()), id: \.element.id) { index, quote in
                            watchRow(quote)

                            if index < watchQuotes.count - 1 {
                                Rectangle()
                                    .fill(Theme.stroke.opacity(0.4))
                                    .frame(height: 0.5)
                            }
                        }
                    }
                }
            }
            .padding(Space.m)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(stockSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func watchRow(_ quote: StockQuote) -> some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(quote.name)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(quote.code)
                    .font(.system(.caption2))
                    .foregroundStyle(Theme.tertiaryText)
                    .monospacedDigit()
            }
            .frame(width: 84, alignment: .leading)

            MiniTrendLine(values: watchTrends[quote.code] ?? [], change: quote.change)
                .frame(height: 30)

            Text(quote.priceText)
                .font(.gmBody.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()

            Text(quote.percentText)
                .font(.gmMeta.weight(.medium))
                .foregroundStyle(GainColor.of(quote.change))
                .monospacedDigit()
                .frame(width: 64, alignment: .trailing)
        }
        .padding(.vertical, 7)
    }

    // MARK: - 醍醐灌顶

    private var dailySection: some View {
        // 每天两段：中午和午夜各换一次，标题里的「下次」跟着一起更新
        TimelineView(.periodic(from: .now, by: 60)) { context in
            SectionBox(
                "醍醐灌顶",
                note: "每天两段 · 下次 \(clockText(DailyPassages.nextChange(now: context.date)))",
                actionTitle: "文库",
                action: { sheet = .library }
            ) {
                QuotePassageView(passage: DailyPassages.passage(now: context.date))
            }
        }
    }

    private func clockText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - 数据

    private func refreshAll() async {
        let weatherTask = Task { await refreshWeatherForVisibleSurface() }
        let quotesTask = Task { await loadWatchQuotes() }
        _ = await weatherTask.value
        _ = await quotesTask.value
    }

    private var weatherLocationName: String {
        if !weather.placeName.isEmpty {
            return weather.placeName
        }
        if settings.place.isSet {
            return settings.place.name
        }
        return settings.useCurrentLocation ? "当前位置" : "未设置城市"
    }

    private var weatherMessage: String {
        if settings.useCurrentLocation {
            return weather.errorMessage
                ?? location.errorMessage
                ?? "定位失败，点这里重试"
        }
        if settings.place.isSet {
            return weather.errorMessage ?? "天气加载失败"
        }
        return "还没设置城市，点这里使用当前位置"
    }

    private func handleWeatherCardTap() {
        if weather.snapshot != nil {
            sheet = .weather
            return
        }
        if !settings.place.isSet && !settings.useCurrentLocation {
            settings.useCurrentLocation = true
        }
        if settings.useCurrentLocation &&
            (location.authorizationStatus == .denied || location.authorizationStatus == .restricted) {
            navigation.send(.present(.settings))
            return
        }
        if !settings.useCurrentLocation && !settings.place.isSet {
            navigation.send(.present(.settings))
            return
        }
        Task { await refreshWeatherForVisibleSurface() }
    }

    private func refreshWeatherForVisibleSurface() async {
        let action = DashboardWeatherRefreshPolicy.action(
            isAppActive: scenePhase == .active,
            isHomeSelected: navigation.selectedTab == .home,
            useCurrentLocation: settings.useCurrentLocation,
            savedPlace: settings.place
        )
        await performWeatherRefresh(action)
    }

    private func performWeatherRefresh(_ action: DashboardWeatherRefreshAction) async {
        switch action {
        case .idle:
            return
        case .savedPlace(let place):
            await weather.load(place: place)
        case .currentLocation(let fallback):
            weather.prepareForLocationLookup()

            if location.authorizationStatus == .denied || location.authorizationStatus == .restricted {
                if let fallback {
                    await weather.load(place: fallback)
                } else {
                    weather.reportLocationFailure("定位权限被拒绝，可在系统设置中开启")
                }
                return
            }

            if let current = location.location {
                await weather.load(
                    latitude: current.coordinate.latitude,
                    longitude: current.coordinate.longitude,
                    placeName: "当前位置"
                )
            }
            location.request()
        }
    }

    private func handleLocationFailure(_ message: String) {
        if settings.place.isSet {
            Task { await weather.load(place: settings.place) }
        } else {
            weather.reportLocationFailure(message)
        }
    }

    private func loadWatchQuotes() async {
        guard !stock.codes.isEmpty else {
            watchQuotes = []
            watchTrends = [:]
            return
        }

        let codes = Array(stock.codes.prefix(4))
        do {
            watchQuotes = try await StockService.quotes(for: codes)
            quoteError = nil
        } catch {
            quoteError = FriendlyError.text(error)
            return
        }

        await withTaskGroup(of: (String, [Double]).self) { group in
            for code in codes {
                group.addTask {
                    let points = (try? await StockService.trend(code: code, points: 24, timeout: 6)) ?? []
                    return (code, points)
                }
            }

            var result: [String: [Double]] = [:]
            for await (code, points) in group {
                result[code] = points
            }
            watchTrends = result
        }
    }
}

/// 迷你播放器独立成 View：只有它订阅 currentTime，避免 0.5 秒一次的进度
/// 更新把整个 Today 页 body 一起失效。
private struct MusicCardView: View {
    @Environment(AudioPlayerService.self) private var player
    let openPlayer: () -> Void

    var body: some View {
        let hasMusic = player.source != .none
        let progress = Binding<Double>(
            get: { player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0 },
            set: { value in
                guard player.duration > 0 else { return }
                player.seek(to: value * player.duration)
            }
        )
        let volume = Binding<Double>(
            get: { player.volume },
            set: { player.volume = $0 }
        )

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Button {
                    openPlayer()
                } label: {
                    musicArtwork
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        openPlayer()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(player.source == .none ? "听点什么" : (player.title.isEmpty ? "正在播放" : player.title))
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(player.source == .none ? "打开播放器，选专辑或导入音频" : player.subtitle)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 22) {
                        transportButton("backward.fill", size: 19) {
                            guard hasMusic else { return }
                            player.previous()
                        }
                        .disabled(!hasMusic)

                        Button {
                            if hasMusic {
                                player.togglePlayPause()
                            } else {
                                openPlayer()
                            }
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 21, weight: .bold))
                                .foregroundStyle(hasMusic ? Theme.accent : Theme.tertiaryText)
                                .frame(width: 34, height: 30)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(player.isPlaying ? "暂停" : "播放")

                        transportButton("forward.fill", size: 19) {
                            guard hasMusic else { return }
                            player.next()
                        }
                        .disabled(!hasMusic)
                    }
                    .padding(.top, 4)
                    .opacity(hasMusic ? 1 : 0.45)
                }

                Spacer(minLength: 0)

                Circle()
                    .fill(Theme.orange)
                    .frame(width: 8, height: 8)
                    .opacity(player.isPlaying ? 1 : 0.25)
                    .padding(.top, 3)
                    .accessibilityHidden(true)
            }

            PlayerSlider(
                value: progress,
                tint: Theme.accent,
                knobColor: Theme.orange,
                isEnabled: hasMusic,
                title: "播放进度"
            )

            HStack(spacing: 10) {
                Image(systemName: "speaker.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                PlayerSlider(
                    value: volume,
                    tint: Theme.accent,
                    knobColor: Theme.accent,
                    isEnabled: player.source == .file,
                    title: "音量"
                )
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .opacity(player.source == .file ? 1 : 0.45)
        }
        .glassCard(corner: 24, padding: 16)
    }

    private func transportButton(_ icon: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 34, height: 30)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var musicArtwork: some View {
        if let image = player.artwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Theme.cardShadow, radius: 6, x: 0, y: 3)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.accent.opacity(0.12))
                Image(systemName: "music.note")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 78, height: 78)
        }
    }
}

/// 播放器滑杆：圆角轨道 + 橙色/蓝色圆点，拖动即 seek
private struct PlayerSlider: View {
    @Binding var value: Double
    var tint: Color
    var knobColor: Color
    var isEnabled: Bool = true
    var title: String = "进度"

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let knob: CGFloat = 18
            let travel = max(width - knob, 1)
            let normalized = CGFloat(min(max(value, 0), 1))
            let x = normalized * travel

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.stroke.opacity(0.55))
                    .frame(height: 4)
                Capsule()
                    .fill(tint)
                    .frame(width: x + knob, height: 4)
                Circle()
                    .fill(knobColor)
                    .frame(width: knob, height: knob)
                    .offset(x: x)
                    .shadow(color: knobColor.opacity(0.28), radius: 4, x: 0, y: 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard isEnabled, travel > 0 else { return }
                        let raw = (gesture.location.x - knob / 2) / travel
                        value = Double(min(max(raw, 0), 1))
                    }
            )
        }
        .frame(height: 22)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int(value * 100))%")
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment:
                value = min(1, value + 0.05)
            case .decrement:
                value = max(0, value - 0.05)
            @unknown default:
                break
            }
        }
    }
}

/// 自选股的迷你 K 线走势：涨红跌绿
private struct MiniTrendLine: View {
    let values: [Double]
    let change: Double

    var body: some View {
        GeometryReader { geometry in
            if values.count > 1, let low = values.min(), let high = values.max(), high > low {
                let points = values.map { CGFloat(($0 - low) / (high - low)) }
                Path { path in
                    for (index, value) in points.enumerated() {
                        let x = geometry.size.width * CGFloat(index) / CGFloat(max(points.count - 1, 1))
                        let y = geometry.size.height * (1 - value)
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(GainColor.of(change), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            } else {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: geometry.size.height / 2))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height / 2))
                }
                .stroke(Theme.stroke.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }
}
