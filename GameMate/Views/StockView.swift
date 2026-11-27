import SwiftUI

struct StockView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case market = "行情"
        case news = "财经新闻"

        var id: String { rawValue }
    }

    @State private var segment: Segment = .market
    @State private var store = StockStore()

    @State private var indices: [StockQuote] = []
    @State private var sectors: [StockService.Sector] = []
    @State private var watchQuotes: [StockQuote] = []
    @State private var news = NewsFeedViewModel(kind: .finance)

    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var lastUpdated: Date?

    @State private var draft = ""
    @State private var hits: [StockService.SearchHit] = []
    @State private var isSearching = false
    @State private var addError: String?
    @FocusState private var inputFocused: Bool

    @State private var sheet: SheetTarget?

    private enum SheetTarget: Identifiable {
        case detail(StockQuote)
        case reading(ReadingLink)
        case voice

        var id: String {
            switch self {
            case .detail(let quote): return "detail-" + quote.code
            case .reading(let link): return "read-" + link.id
            case .voice: return "voice"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ChipBar(items: Segment.allCases, title: { $0.rawValue }, selection: $segment)

            switch segment {
            case .market:
                marketContent
            case .news:
                newsContent
            }
        }
        .task { await reload() }
        .task(id: segment) {
            if segment == .news { await news.load() }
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
            case .voice:
                // 说完把话填进搜索框，命中一只就直接加进自选
                VoiceInputSheet(hint: "说出股票名称或代码，比如「贵州茅台」") { spoken in
                    draft = spoken
                    Task { await performLookup() }
                }
            }
        }
    }

    // MARK: - 行情

    private var marketContent: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            marketSection
            sectorSection
            watchSection
            addSection
        }
    }

    private var marketSection: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("大盘")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                if let lastUpdated {
                    Text(Format.relative(lastUpdated))
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            if indices.isEmpty {
                if let errorMessage {
                    ErrorCard(message: errorMessage) {
                        Task { await reload() }
                    }
                } else {
                    LoadingView().card()
                }
            } else {
                HStack(spacing: Space.s) {
                    ForEach(indices) { quote in
                        indexCard(quote)
                    }
                }
            }
        }
    }

    private func indexCard(_ quote: StockQuote) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(quote.name)
                .font(.gmMeta)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(quote.priceText)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(changeColor(quote))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(quote.percentText)
                .font(.gmMeta.weight(.medium))
                .foregroundStyle(changeColor(quote))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.m)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke.opacity(0.6), lineWidth: 1)
        )
    }

    // MARK: - 板块

    @ViewBuilder
    private var sectorSection: some View {
        if !sectors.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("板块")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)

                GroupCard {
                    let top = Array(sectors.prefix(5))
                    ForEach(Array(top.enumerated()), id: \.element.id) { index, sector in
                        GroupRow(showDivider: index < top.count - 1) {
                            HStack(spacing: Space.m) {
                                Text(sector.name)
                                    .font(.gmBody)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: Space.s)
                                if !sector.leaderName.isEmpty {
                                    Text("领涨 \(sector.leaderName)")
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.tertiaryText)
                                        .lineLimit(1)
                                }
                                Text(percentText(sector.changePercent))
                                    .font(.gmBody.weight(.semibold))
                                    .foregroundStyle(percentColor(sector.changePercent))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 自选

    private var watchSection: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("自选股")
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)

            if store.isEmpty {
                HStack(spacing: Space.s) {
                    Image(systemName: "star")
                        .foregroundStyle(Theme.tertiaryText)
                    Text("还没有自选，下面搜名字或者输代码就能加")
                        .font(.gmBody)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer(minLength: 0)
                }
                .card()
            } else if watchQuotes.isEmpty && isLoading {
                LoadingView().card()
            } else {
                GroupCard {
                    ForEach(Array(watchQuotes.enumerated()), id: \.element.id) { index, quote in
                        GroupRow(showDivider: index < watchQuotes.count - 1) {
                            Button {
                                sheet = .detail(quote)
                            } label: {
                                watchRow(quote)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("移出自选", role: .destructive) {
                                    store.remove(quote.code)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func watchRow(_ quote: StockQuote) -> some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(quote.name)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(quote.code.uppercased())
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
            Spacer(minLength: Space.s)
            VStack(alignment: .trailing, spacing: 2) {
                Text(quote.priceText)
                    .font(.gmBody.weight(.semibold))
                    .foregroundStyle(changeColor(quote))
                Text(quote.percentText)
                    .font(.gmMeta)
                    .foregroundStyle(changeColor(quote))
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    // MARK: - 添加

    private var addSection: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Button {
                    sheet = .voice
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.cardHigh))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("语音搜索股票")

                TextField("搜名字或输代码，如 茅台 / 600519", text: $draft)
                    .font(.gmBody)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused($inputFocused)
                    .onSubmit {
                        inputFocused = false
                        Task { await performLookup() }
                    }
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.cardHigh)
                    )

                Button {
                    Task { await performLookup() }
                } label: {
                    Group {
                        if isSearching {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("添加")
                                .font(.gmSection)
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 38)
                    .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
            }

            if let addError {
                Text(addError)
                    .font(.gmMeta)
                    .foregroundStyle(.orange)
            }

            if !hits.isEmpty {
                GroupCard {
                    ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                        GroupRow(showDivider: index < hits.count - 1) {
                            Button {
                                add(hit)
                            } label: {
                                HStack(spacing: Space.s) {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(Theme.accent)
                                    Text(hit.name)
                                        .font(.gmBody.weight(.medium))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(hit.code.uppercased())
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.tertiaryText)
                                    Spacer(minLength: 0)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        // 边打边搜：输入停顿 300ms 再发请求，避免每敲一个字都查一次
        .task(id: draft) {
            let query = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else {
                hits = []
                addError = nil
                return
            }
            guard query.contains(where: { !$0.isNumber }) else {
                hits = []
                return
            }
            addError = nil
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }

            isSearching = true
            defer { isSearching = false }
            do {
                let found = try await StockService.search(query)
                guard !Task.isCancelled else { return }
                hits = found
                if found.isEmpty {
                    addError = "没搜到「\(query)」，换个名字试试"
                }
            } catch {
                guard !Task.isCancelled else { return }
                addError = FriendlyError.text(error)
            }
        }
    }

    /// 纯数字直接加；有汉字就去搜索，让用户点一下
    private func performLookup() async {
        addError = nil
        let input = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        if input.allSatisfy({ $0.isNumber }) {
            if let code = StockService.normalize(input) {
                finishAdd(code)
            } else {
                addError = StockError.badCode.errorDescription
            }
            return
        }

        // 列表已经出来了就让用户自己点，只有一个候选才替他们加
        if hits.count == 1 {
            finishAdd(hits[0].code)
            return
        }
        if !hits.isEmpty {
            inputFocused = false
            return
        }

        isSearching = true
        defer { isSearching = false }
        let found = (try? await StockService.search(input)) ?? []
        if found.isEmpty {
            addError = "没搜到「\(input)」，换个名字试试"
        } else if found.count == 1 {
            finishAdd(found[0].code)
        } else {
            hits = found
            inputFocused = false
        }
    }

    private func add(_ hit: StockService.SearchHit) {
        finishAdd(hit.code)
    }

    private func finishAdd(_ code: String) {
        if let message = store.add(code) {
            addError = message
        } else {
            inputFocused = false
            draft = ""
            hits = []
            Task { await loadWatchQuotes() }
        }
    }

    // MARK: - 新闻

    @ViewBuilder
    private var newsContent: some View {
        if news.isLoading && news.items.isEmpty {
            LoadingView().card()
        } else if let error = news.errorMessage, news.items.isEmpty {
            ErrorCard(message: error) {
                Task { await news.load(force: true) }
            }
        } else if news.items.isEmpty {
            EmptyStateView(icon: "newspaper", title: "暂时没有财经新闻")
                .card()
        } else {
            ForEach(news.items) { item in
                Button {
                    if let link = item.link { sheet = .reading(ReadingLink(link)) }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.gmBody.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(3)
                        HStack(spacing: Space.s) {
                            Text(item.source)
                                .font(.gmMeta)
                                .foregroundStyle(Theme.accentAlt)
                            Text(Format.relative(item.publishedAt))
                                .font(.gmMeta)
                                .foregroundStyle(Theme.tertiaryText)
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: Space.m)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 数据

    private func reload() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            indices = try await StockService.quotes(for: StockService.indexCodes)
            lastUpdated = Date()
        } catch {
            errorMessage = FriendlyError.text(error)
        }

        if let list = try? await StockService.sectors() {
            sectors = list
        }

        await loadWatchQuotes()
    }

    private func loadWatchQuotes() async {
        guard !store.codes.isEmpty else {
            watchQuotes = []
            return
        }
        watchQuotes = (try? await StockService.quotes(for: store.codes)) ?? []
    }

    /// 中国市场习惯：红涨绿跌
    private func changeColor(_ quote: StockQuote) -> Color {
        if quote.isUp { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if quote.isDown { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.secondaryText
    }

    private func percentColor(_ value: Double) -> Color {
        if value > 0 { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if value < 0 { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.secondaryText
    }

    private func percentText(_ value: Double) -> String {
        let sign = value > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", value))%"
    }
}

// MARK: - 个股详情

struct StockDetailView: View {
    let quote: StockQuote

    @Environment(\.dismiss) private var dismiss
    @State private var flow: StockService.MoneyFlow?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    header
                    grid
                    if let flow {
                        flowCard(flow)
                    }
                    Text("行情与资金数据来自腾讯财经、新浪财经，可能有延迟")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .padding(.top, Space.xs)
                }
                .padding(Space.l)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle(quote.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                flow = try? await StockService.moneyFlow(code: quote.code)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(quote.code.uppercased())
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(quote.priceText)
                    .font(.gmHero)
                    .foregroundStyle(color)
                Text("\(quote.changeText)  \(quote.percentText)")
                    .font(.gmSection)
                    .foregroundStyle(color)
            }
            if !quote.time.isEmpty {
                Text("更新于 \(quote.time)")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var grid: some View {
        VStack(spacing: 0) {
            row("今开", String(format: "%.2f", quote.open))
            divider
            row("昨收", String(format: "%.2f", quote.previousClose))
            divider
            row("最高", String(format: "%.2f", quote.high))
            divider
            row("最低", String(format: "%.2f", quote.low))
            divider
            row("成交量", String(format: "%.0f 手", quote.volume))
            divider
            row("成交额", String(format: "%.0f 万元", quote.turnover))
        }
        .card(padding: 0)
    }

    private func flowCard(_ flow: StockService.MoneyFlow) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                Text("资金动向")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(moneyText(flow.mainNet))
                    .font(.gmBody.weight(.semibold))
                    .foregroundStyle(moneyColor(flow.mainNet))
            }
            Text("主力净流入")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)

            divider

            flowRow("超大单", flow.superNet)
            divider
            flowRow("大单", flow.bigNet)
            divider
            flowRow("中单", flow.mediumNet)
            divider
            flowRow("小单", flow.smallNet)
        }
        .card()
    }

    private func flowRow(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title)
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(moneyText(value))
                .font(.gmBody.weight(.medium))
                .foregroundStyle(moneyColor(value))
        }
        .padding(.vertical, Space.xs)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke.opacity(0.5))
            .frame(height: 1)
            .padding(.leading, Space.l)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(value)
                .font(.gmBody.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
    }

    private func moneyText(_ value: Double) -> String {
        let sign = value > 0 ? "+" : (value < 0 ? "-" : "")
        let magnitude = abs(value)
        if magnitude >= 100_000_000 {
            return "\(sign)\(String(format: "%.2f", magnitude / 100_000_000))亿"
        }
        if magnitude >= 10_000 {
            return "\(sign)\(String(format: "%.0f", magnitude / 10_000))万"
        }
        return "\(sign)\(String(format: "%.0f", magnitude))"
    }

    private func moneyColor(_ value: Double) -> Color {
        if value > 0 { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if value < 0 { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.secondaryText
    }

    private var color: Color {
        if quote.isUp { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if quote.isDown { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.textPrimary
    }
}