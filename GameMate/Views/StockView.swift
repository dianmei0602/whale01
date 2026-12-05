import SwiftUI

struct StockView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case market = "行情"
        case news = "财经新闻"

        var id: String { rawValue }
    }

    var initialCode: String? = nil

    @Environment(StockStore.self) private var store

    @State private var segment: Segment = .market
    @State private var openedInitialCode = false
    @State private var indices: [StockQuote] = []
    @State private var indexTrends: [String: [Double]] = [:]
    @State private var sectors: [StockService.Sector] = []
    @State private var watchQuotes: [StockQuote] = []
    @State private var news = NewsFeedViewModel(kind: .finance)
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var watchError: String?
    @State private var lastUpdated: Date?
    @State private var sheet: SheetTarget?

    private enum SheetTarget: Identifiable {
        case detail(StockQuote)
        case reading(ReadingLink)

        var id: String {
            switch self {
            case .detail(let quote): return "detail-" + quote.code
            case .reading(let link): return "read-" + link.id
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StockSearchAddView {
                Task { await loadWatchQuotes() }
            }

            SegmentedBar(items: Segment.allCases, title: { $0.rawValue }, selection: $segment)

            switch segment {
            case .market:
                StockMarketContentView(
                    indices: indices,
                    indexTrends: indexTrends,
                    sectors: sectors,
                    watchQuotes: watchQuotes,
                    watchIsEmpty: store.isEmpty,
                    isLoading: isLoading,
                    errorMessage: errorMessage,
                    watchError: watchError,
                    lastUpdated: lastUpdated,
                    news: news,
                    onReload: { await reload() },
                    onReloadWatch: { await loadWatchQuotes() },
                    onSelectWatch: { sheet = .detail($0) },
                    onDeleteWatch: { store.remove($0) },
                    onOpenLink: { sheet = .reading($0) }
                )
            case .news:
                StockNewsView(news: news) { sheet = .reading($0) }
            }
        }
        .task { await reload(forceNews: false) }
        .onReceive(NotificationCenter.default.publisher(for: .stockRefreshRequested)) { _ in
            Task { await reloadCurrentSegment() }
        }
        .task(id: segment) {
            if segment == .news {
                await news.load()
            }
        }
        .onChange(of: store.codes) { _, _ in
            Task { await loadWatchQuotes() }
        }
        .sheet(item: $sheet) { target in
            switch target {
            case .detail(let quote):
                StockDetailView(quote: quote)
            case .reading(let link):
                SafariView(url: link.url)
                    .ignoresSafeArea()
            }
        }
    }

    @MainActor
    private func reloadCurrentSegment() async {
        switch segment {
        case .market:
            await reload(forceNews: false)
        case .news:
            await news.load(force: true)
        }
    }

    @MainActor
    private func reload(forceNews: Bool = false) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        async let indicesResult: Result<[StockQuote], Error> = {
            do {
                return .success(try await StockService.quotes(for: StockService.indexCodes))
            } catch {
                return .failure(error)
            }
        }()
        async let sectorsResult = try? StockService.sectors()
        async let watchTask: Void = loadWatchQuotes()

        switch await indicesResult {
        case .success(let fetched):
            indices = fetched
            lastUpdated = Date()
        case .failure(let error):
            errorMessage = FriendlyError.text(error)
        }

        if let list = await sectorsResult {
            sectors = list
        }

        _ = await watchTask

        Task { await loadIndexTrends() }
        if forceNews || (news.items.isEmpty && !news.isLoading) {
            Task { await news.load(force: forceNews) }
        }
    }

    private func loadIndexTrends() async {
        let codes = indices.map(\.code)
        guard !codes.isEmpty else { return }

        await withTaskGroup(of: (String, [Double]).self) { group in
            for code in codes {
                group.addTask {
                    let points = (try? await StockService.trend(code: code, points: 28, timeout: 6)) ?? []
                    return (code, points)
                }
            }

            var result: [String: [Double]] = [:]
            for await (code, points) in group {
                result[code] = points
            }
            indexTrends = result
        }
    }

    private func loadWatchQuotes() async {
        guard !store.codes.isEmpty else {
            watchQuotes = []
            return
        }
        do {
            watchQuotes = try await StockService.quotes(for: store.codes)
            watchError = nil
            openInitialStockIfNeeded()
        } catch {
            watchError = FriendlyError.text(error)
        }
    }

    private func openInitialStockIfNeeded() {
        guard !openedInitialCode,
              let initialCode,
              let quote = watchQuotes.first(where: { $0.code == initialCode }) else {
            return
        }
        openedInitialCode = true
        sheet = .detail(quote)
    }
}

extension Notification.Name {
    static let stockRefreshRequested = Notification.Name("gm.stock.refresh")
}
