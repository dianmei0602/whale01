import SwiftUI

/// 个股资料 5 分钟缓存：同一只股票反复打开时先出内容，再后台刷新
@MainActor
private final class StockDetailCache {
    static let shared = StockDetailCache()
    private var entries: [String: (data: StockDetailData, at: Date)] = [:]
    private let ttl: TimeInterval = 300

    func get(_ code: String) -> StockDetailData? {
        guard let entry = entries[code], Date().timeIntervalSince(entry.at) < ttl else {
            entries[code] = nil
            return nil
        }
        return entry.data
    }

    func set(_ code: String, _ data: StockDetailData) {
        entries[code] = (data, Date())
        if entries.count > 20 {
            for key in Array(entries.keys) {
                if let entry = entries[key], Date().timeIntervalSince(entry.at) >= ttl {
                    entries[key] = nil
                }
            }
        }
    }

    func remove(_ code: String) {
        entries[code] = nil
    }
}

struct StockDetailView: View {
    let quote: StockQuote

    @Environment(\.dismiss) private var dismiss
    @Environment(StockStore.self) private var stockStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flow: StockService.MoneyFlow?
    @State private var details: StockDetailData?
    @State private var loadingDetails = true
    @State private var tab: StockDetailTab = .overview
    @State private var detent: PresentationDetent = .large

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        StockDetailHeaderView(quote: quote)
                        if let flow {
                            StockMoneyFlowCard(flow: flow)
                        }

                        if loadingDetails {
                            LoadingView().card()
                        } else if let details, StockDetailContent.hasContent(details) {
                            SegmentedBar(
                                items: StockDetailTab.allCases,
                                title: { $0.rawValue },
                                selection: $tab
                            )
                            .id("detailTabs")
                            StockDetailTabView(tab: tab, data: details)
                        } else {
                            ErrorCard(message: "公司资料暂时没有拿到，稍后再试") {
                                Task { await reload() }
                            }
                        }

                        Text("行情与资金数据来自腾讯财经、新浪财经，公司资料来自东方财富，可能有延迟")
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.top, Space.xs)
                    }
                    .padding(Space.l)
                }
                .scrollIndicators(.hidden)
                .refreshable { await reload() }
                .onChange(of: tab) { _, _ in
                    // 切换页签时回到页签栏，避免停在上一页的滚动位置
                    GMMotion.run(GMMotion.standard, reduceMotion: reduceMotion) {
                        proxy.scrollTo("detailTabs", anchor: .top)
                    }
                }
                .background(AppBackground())
                .navigationTitle(quote.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            toggleWatch()
                        } label: {
                            Image(systemName: isWatched ? "star.fill" : "star")
                                .foregroundStyle(isWatched ? Theme.orange : Theme.accent)
                        }
                        .accessibilityLabel(
                            isWatched ? StockSemantics.removeWatch : StockSemantics.addWatch
                        )
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("关闭") { dismiss() }
                    }
                }
                .task { await loadFlow() }
                .task { await loadDetails() }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
    }

    private var isWatched: Bool {
        stockStore.codes.contains(quote.code)
    }

    @MainActor
    private func toggleWatch() {
        if isWatched {
            stockStore.remove(quote.code)
        } else {
            _ = stockStore.add(quote.code)
        }
    }

    @MainActor
    private func loadFlow() async {
        flow = try? await StockService.moneyFlow(code: quote.code)
    }

    @MainActor
    private func loadDetails(force: Bool = false) async {
        if !force, let cached = StockDetailCache.shared.get(quote.code) {
            details = cached
            loadingDetails = false
            return
        }
        loadingDetails = true
        let data = await StockService.detail(code: quote.code)
        details = data
        StockDetailCache.shared.set(quote.code, data)
        loadingDetails = false
    }

    @MainActor
    private func reload() async {
        StockDetailCache.shared.remove(quote.code)
        await loadFlow()
        await loadDetails(force: true)
    }
}
