import SwiftUI

struct StockMarketContentView: View {
    let indices: [StockQuote]
    let indexTrends: [String: [Double]]
    let sectors: [StockService.Sector]
    let watchQuotes: [StockQuote]
    let watchIsEmpty: Bool
    let isLoading: Bool
    let errorMessage: String?
    let watchError: String?
    let lastUpdated: Date?
    let news: NewsFeedViewModel
    let onReload: () async -> Void
    let onReloadWatch: () async -> Void
    let onSelectWatch: (StockQuote) -> Void
    let onDeleteWatch: (String) -> Void
    let onOpenLink: (ReadingLink) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StockWatchlistView(
                quotes: watchQuotes,
                isEmpty: watchIsEmpty,
                isLoading: isLoading,
                watchError: watchError,
                onRetry: onReloadWatch,
                onSelect: onSelectWatch,
                onDelete: onDeleteWatch
            )
            StockMarketSection(
                indices: indices,
                indexTrends: indexTrends,
                lastUpdated: lastUpdated,
                errorMessage: errorMessage,
                onRetry: onReload
            )
            StockSectorSection(sectors: sectors)
            StockFlashSection(news: news, onOpenLink: onOpenLink)
        }
    }
}

struct StockMarketSection: View {
    let indices: [StockQuote]
    let indexTrends: [String: [Double]]
    let lastUpdated: Date?
    let errorMessage: String?
    let onRetry: () async -> Void

    var body: some View {
        SectionBox("大盘", note: lastUpdated.map { Format.relative($0) }) {
            if indices.isEmpty {
                if let errorMessage {
                    ErrorCard(message: errorMessage) {
                        Task { await onRetry() }
                    }
                } else {
                    LoadingView().card()
                }
            } else {
                GroupCard {
                    ForEach(Array(indices.enumerated()), id: \.element.id) { index, quote in
                        GroupRow(showDivider: index < indices.count - 1) {
                            HStack(spacing: Space.m) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(quote.name)
                                        .font(.gmBody.weight(.medium))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(quote.priceText)
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.secondaryText)
                                        .monospacedDigit()
                                }
                                Spacer(minLength: Space.s)
                                Sparkline(
                                    points: indexTrends[quote.code] ?? [],
                                    color: GainColor.of(quote.change)
                                )
                                .frame(width: 84, height: 28)
                                Text(quote.percentText)
                                    .font(.gmMeta.weight(.semibold))
                                    .foregroundStyle(GainColor.of(quote.change))
                                    .monospacedDigit()
                                    .frame(width: 62, alignment: .trailing)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct StockSectorSection: View {
    let sectors: [StockService.Sector]

    @ViewBuilder
    var body: some View {
        if !sectors.isEmpty {
            SectionBox("板块") {
                GroupCard {
                    let top = Array(sectors.prefix(4))
                    ForEach(Array(top.enumerated()), id: \.element.id) { index, sector in
                        GroupRow(showDivider: index < top.count - 1) {
                            HStack(spacing: Space.m) {
                                Text(sector.name)
                                    .font(.gmBody.weight(.medium))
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
                                    .monospacedDigit()
                                    .foregroundStyle(GainColor.of(sector.changePercent))
                            }
                        }
                    }
                }
            }
        }
    }

    private func percentText(_ value: Double) -> String {
        let sign = value > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", value))%"
    }
}

struct StockFlashSection: View {
    let news: NewsFeedViewModel
    let onOpenLink: (ReadingLink) -> Void

    @ViewBuilder
    var body: some View {
        SectionBox("快讯", note: news.lastUpdated.map { Format.relative($0) }) {
            if news.isLoading && news.items.isEmpty {
                LoadingView().card()
            } else if let error = news.errorMessage, news.items.isEmpty {
                ErrorCard(message: error) {
                    Task { await news.load(force: true) }
                }
            } else if news.items.isEmpty {
                Text("暂无快讯")
                    .font(.gmBody)
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
            } else {
                GroupCard {
                    let items = Array(news.items.prefix(3))
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        GroupRow(showDivider: index < items.count - 1) {
                            Button {
                                if let link = item.link {
                                    onOpenLink(ReadingLink(link))
                                }
                            } label: {
                                HStack(alignment: .top, spacing: Space.s) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.title)
                                            .font(.gmBody.weight(.medium))
                                            .foregroundStyle(Theme.textPrimary)
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(2)
                                        Text(Format.relative(item.publishedAt))
                                            .font(.gmMeta)
                                            .foregroundStyle(Theme.tertiaryText)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.tertiaryText)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

struct Sparkline: View {
    let points: [Double]
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            if points.count > 1, let low = points.min(), let high = points.max() {
                let span = high - low
                Path { path in
                    for (index, value) in points.enumerated() {
                        let x = proxy.size.width * CGFloat(index) / CGFloat(points.count - 1)
                        let ratio = span == 0 ? 0.5 : (value - low) / span
                        let y = proxy.size.height * (1 - CGFloat(ratio))
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
