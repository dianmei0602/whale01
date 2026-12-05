import SwiftUI

struct StockNewsView: View {
    let news: NewsFeedViewModel
    let onOpenLink: (ReadingLink) -> Void

    @ViewBuilder
    var body: some View {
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
            VStack(alignment: .leading, spacing: Space.l) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text(group.id)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.secondaryText)
                            .padding(.leading, 2)

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: Space.m),
                                GridItem(.flexible(), spacing: Space.m)
                            ],
                            spacing: Space.m
                        ) {
                            ForEach(group.items) { item in
                                card(item)
                            }
                        }
                    }
                }
            }
        }
    }

    /// 按天分组，两列卡片，不再一整条竖排
    private struct NewsGroup: Identifiable {
        let id: String
        let items: [NewsItem]
    }

    private var groups: [NewsGroup] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"

        var order: [String] = []
        var buckets: [String: [NewsItem]] = [:]

        for item in news.items {
            let date = item.publishedAt ?? Date()
            let key: String
            if calendar.isDateInToday(date) {
                key = "今天"
            } else if calendar.isDateInYesterday(date) {
                key = "昨天"
            } else {
                key = formatter.string(from: date)
            }
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }

        return order.map { NewsGroup(id: $0, items: buckets[$0] ?? []) }
    }

    private func card(_ item: NewsItem) -> some View {
        Button {
            if let link = item.link {
                onOpenLink(ReadingLink(link))
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(item.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(item.source)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.accentAlt)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(Format.relative(item.publishedAt))
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .glassRow(padding: Space.m, corner: 14)
        }
        .buttonStyle(.plain)
    }
}
