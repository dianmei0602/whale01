import SwiftUI

struct StockNewsView: View {
    let news: NewsFeedViewModel
    let onOpenLink: (ReadingLink) -> Void

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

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
                if let error = news.errorMessage {
                    HStack(spacing: 4) {
                        Image(systemName: "wifi.slash")
                        Text("离线内容 · \(error)")
                    }
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
                }

                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: Space.s) {
                        groupHeader(group)

                        if let lead = group.items.first {
                            featuredCard(lead)
                        }

                        let rest = Array(group.items.dropFirst())
                        if !rest.isEmpty {
                            VStack(spacing: 0) {
                                ForEach(Array(rest.enumerated()), id: \.element.id) { index, item in
                                    newsRow(item)
                                    if index < rest.count - 1 {
                                        Rectangle()
                                            .fill(Theme.stroke.opacity(0.45))
                                            .frame(height: 0.5)
                                            .padding(.horizontal, Space.m)
                                    }
                                }
                            }
                            .glassCard(corner: 18, padding: 0, tint: Theme.accentAlt)
                        }
                    }
                }
            }
        }
    }

    private struct NewsGroup: Identifiable {
        let id: String
        let items: [NewsItem]
    }

    private var groups: [NewsGroup] {
        let calendar = Calendar.current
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
                key = Self.dayFormatter.string(from: date)
            }
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }

        return order.map { NewsGroup(id: $0, items: buckets[$0] ?? []) }
    }

    private func groupHeader(_ group: NewsGroup) -> some View {
        HStack(spacing: Space.xs) {
            Text(group.id)
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
            Text("\(group.items.count) 条")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.accentAlt)
                .monospacedDigit()
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(Theme.accentAlt.opacity(0.14)))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
    }

    private func featuredCard(_ item: NewsItem) -> some View {
        Button {
            if let link = item.link {
                onOpenLink(ReadingLink(link))
            }
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    Text(item.source)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.accentAlt)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.accentAlt.opacity(0.14)))

                    Spacer(minLength: 0)

                    Text(Format.relative(item.publishedAt))
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                        .monospacedDigit()
                }

                Text(item.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(corner: 18, padding: Space.m, tint: Theme.accent)
        }
        .buttonStyle(PressableCardStyle())
    }

    private func newsRow(_ item: NewsItem) -> some View {
        Button {
            if let link = item.link {
                onOpenLink(ReadingLink(link))
            }
        } label: {
            HStack(alignment: .top, spacing: Space.s) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.gmBody.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: Space.s) {
                        Text(item.source)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.accentAlt)
                            .lineLimit(1)
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                        Text(Format.relative(item.publishedAt))
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                            .monospacedDigit()
                        Spacer(minLength: 0)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
