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
    @State private var taskRuns = ScheduledTaskRunStore.shared
    @State private var selectedTaskRun: ScheduledTaskRun?
    @State private var watchTrends: [String: [Double]] = [:]
    @State private var quoteError: String?
    @State private var lastWeatherRefreshAt: Date?
    @State private var sheet: SheetTarget? = ProcessInfo.processInfo.arguments.contains("-openPlayer") ? .player : nil
    @State private var passageOffset = 0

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
        .sheet(item: $selectedTaskRun) { run in
            ScheduledTaskRunDetailView(run: run)
        }
        .task {
            weather.restoreCachedPlace(settings.useCurrentLocation ? nil : settings.place)
            lastWeatherRefreshAt = weather.lastUpdated
            await refreshInitial()
        }
        .onChange(of: navigation.selectedTab) { _, tab in
            guard tab == .home else { return }
            Task { await refreshWeatherForVisibleSurface(force: false) }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await refreshWeatherForVisibleSurface(force: false) }
        }
        .onChange(of: stock.codes) { _, _ in
            Task { await loadWatchQuotes() }
        }
        .onChange(of: settings.place) { _, newPlace in
            lastWeatherRefreshAt = Date()
            Task { await weather.load(place: newPlace) }
        }
        .onChange(of: settings.useCurrentLocation) { _, enabled in
            if !enabled {
                lastWeatherRefreshAt = Date()
                Task { await weather.load(place: settings.place) }
            } else {
                Task { await refreshWeatherForVisibleSurface(force: true) }
            }
        }
        .onChange(of: location.location) { _, newLocation in
            guard let newLocation, settings.useCurrentLocation else { return }
            lastWeatherRefreshAt = Date()
            Task {
                await weather.load(
                    latitude: newLocation.coordinate.latitude,
                    longitude: newLocation.coordinate.longitude,
                    placeName: location.placeName ?? "当前位置"
                )
            }
        }
        .onChange(of: location.placeName) { _, resolvedName in
            guard settings.useCurrentLocation, let resolvedName, !resolvedName.isEmpty else { return }
            weather.placeName = resolvedName
        }
        .onChange(of: location.errorMessage) { _, message in
            guard let message, settings.useCurrentLocation else { return }
            handleLocationFailure(message)
        }
    }

    // MARK: - 顶部

    private var greetingTitle: String {
        let name = settings.assistantName.trimmingCharacters(in: .whitespacesAndNewlines)
        let hour = Calendar.current.component(.hour, from: Date())
        let period: String
        switch hour {
        case 5..<11: period = "早上好"
        case 11..<14: period = "中午好"
        case 14..<18: period = "下午好"
        default: period = "晚上好"
        }
        return name.isEmpty ? period : "\(period)，\(name)"
    }

    private var header: some View {
        PageHeader(title: greetingTitle, subtitle: Format.todayTitle()) {
            HStack(spacing: Space.s) {
                if VolcanoConfig.isConfigured {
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
        let latestRun = taskRuns.runs.first
        if !items.isEmpty || latestRun != nil {
            let visible = Array(items.prefix(3))
            let noteText: String = {
                if taskRuns.unreadCount > 0 {
                    return "\(taskRuns.unreadCount) 条新结果"
                }
                if let first = items.first {
                    return "\(items.count) 条 · 最近 \(ProactiveMessages.timeText(first.nextRun))"
                }
                return "最近有执行记录"
            }()
            SectionBox(
                "主动消息",
                note: noteText,
                actionTitle: "管理",
                action: { navigation.send(.present(.proactive)) }
            ) {
                VStack(spacing: 0) {
                    if let latestRun {
                        Button {
                            taskRuns.markAllRead()
                            selectedTaskRun = latestRun
                        } label: {
                            HStack(alignment: .top, spacing: Space.s) {
                                Image(systemName: latestRun.failed ? "exclamationmark.triangle.fill" : "sparkles")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(latestRun.failed ? Theme.warning : Theme.accent)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill((latestRun.failed ? Theme.warning : Theme.accent).opacity(0.12)))

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(latestRun.prompt)
                                            .font(.gmBody.weight(.semibold))
                                            .foregroundStyle(Theme.textPrimary)
                                            .lineLimit(1)
                                        if taskRuns.unreadCount > 0 {
                                            Text("新")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(Theme.accent))
                                        }
                                    }
                                    Text(latestRun.text)
                                        .font(.caption)
                                        .foregroundStyle(latestRun.failed ? Theme.warning : Theme.secondaryText)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }

                                Spacer(minLength: Space.xs)

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.tertiaryText)
                                    .padding(.top, 4)
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if !visible.isEmpty {
                            Divider().overlay(Theme.stroke)
                        }
                    }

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
                RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                    .fill(weatherSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 4)
        }
        .buttonStyle(PressableCardStyle())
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
        VStack(alignment: .leading, spacing: Space.m) {
            Button {
                navigation.send(.present(.stock(code: nil)))
            } label: {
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
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if stock.codes.isEmpty {
                Button {
                    navigation.send(.present(.stock(code: nil)))
                } label: {
                    Text("还没有自选股，点这里添加")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, Space.s)
                }
                .buttonStyle(.plain)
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
                        Button {
                            navigation.send(.present(.stock(code: quote.code)))
                        } label: {
                            watchRow(quote)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if index < watchQuotes.count - 1 {
                            Rectangle()
                                .fill(Theme.stroke.opacity(0.4))
                                .frame(height: 0.5)
                        }
                    }
                }
            }
        }
        .padding(Space.l)
        .background(
            RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                .fill(stockSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: GlassSoft.rCard, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
        .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 4)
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
        // 每天两段：中午和午夜各换一次，同时支持卡片内一键「换一篇」
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let all = DailyPassages.all
            let baseIndex = DailyPassages.index(now: context.date)
            let currentPassage: DailyPassage = all.isEmpty
                ? DailyPassages.passage(now: context.date)
                : all[(baseIndex + passageOffset) % all.count]

            SectionBox(
                "醍醐灌顶",
                note: "每天两段 · 下次 \(clockText(DailyPassages.nextChange(now: context.date)))",
                actionTitle: "文库",
                action: { sheet = .library }
            ) {
                QuotePassageView(
                    passage: currentPassage,
                    compactCard: true,
                    onSwap: all.count > 1 ? {
                        GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                            passageOffset += 1
                        }
                    } : nil
                )
            }
        }
    }

    private func clockText(_ date: Date) -> String {
        Format.clock(date)
    }

    // MARK: - 数据

    private func refreshAll() async {
        let weatherTask = Task { await refreshWeatherForVisibleSurface(force: true) }
        let quotesTask = Task { await loadWatchQuotes() }
        _ = await weatherTask.value
        _ = await quotesTask.value
    }

    private func refreshInitial() async {
        let weatherTask = Task { await refreshWeatherForVisibleSurface(force: false) }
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
        Task { await refreshWeatherForVisibleSurface(force: true) }
    }

    private func refreshWeatherForVisibleSurface(force: Bool) async {
        let now = Date()
        if lastWeatherRefreshAt == nil {
            lastWeatherRefreshAt = weather.lastUpdated
        }
        let action = DashboardWeatherRefreshPolicy.action(
            isAppActive: scenePhase == .active,
            isHomeSelected: navigation.selectedTab == .home,
            useCurrentLocation: settings.useCurrentLocation,
            savedPlace: settings.place,
            force: force,
            lastRefreshAt: lastWeatherRefreshAt,
            now: now
        )
        await performWeatherRefresh(action, now: now)
    }

    private func performWeatherRefresh(_ action: DashboardWeatherRefreshAction, now: Date) async {
        switch action {
        case .idle:
            return
        case .savedPlace(let place):
            lastWeatherRefreshAt = now
            await weather.load(place: place)
        case .currentLocation(let fallback):
            weather.prepareForLocationLookup()

            if location.authorizationStatus == .denied || location.authorizationStatus == .restricted {
                lastWeatherRefreshAt = now
                if let fallback {
                    await weather.load(place: fallback)
                } else {
                    weather.reportLocationFailure("定位权限被拒绝，可在系统设置中开启")
                }
                return
            }

            // 仅发起一次定位请求，由定位回调统一触发天气加载，避免旧坐标和新坐标连续双发请求
            lastWeatherRefreshAt = now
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
