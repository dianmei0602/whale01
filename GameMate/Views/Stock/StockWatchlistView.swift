import SwiftUI

struct StockWatchlistView: View {
    let quotes: [StockQuote]
    let isEmpty: Bool
    let isLoading: Bool
    let watchError: String?
    let onRetry: () async -> Void
    let onSelect: (StockQuote) -> Void
    let onDelete: (String) -> Void

    var body: some View {
        SectionBox("自选股") {
            if isEmpty {
                HStack(spacing: Space.s) {
                    Image(systemName: "star")
                        .foregroundStyle(Theme.tertiaryText)
                    Text("还没有自选，下面搜名字或者输代码就能加")
                        .font(.gmBody)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer(minLength: 0)
                }
                .card()
            } else if quotes.isEmpty && isLoading {
                LoadingView().card()
            } else if quotes.isEmpty, let watchError {
                ErrorCard(message: watchError) {
                    Task { await onRetry() }
                }
            } else {
                VStack(alignment: .leading, spacing: Space.s) {
                    GroupCard {
                        ForEach(Array(quotes.enumerated()), id: \.element.id) { index, quote in
                            GroupRow(showDivider: index < quotes.count - 1) {
                                SwipeRow(
                                    showsComplete: false,
                                    onComplete: {},
                                    onDelete: { onDelete(quote.code) }
                                ) {
                                    Button {
                                        onSelect(quote)
                                    } label: {
                                        row(quote)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(StockSemantics.removeWatch, role: .destructive) {
                                            onDelete(quote.code)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if let watchError {
                        Text(watchError)
                            .font(.caption)
                            .foregroundStyle(Theme.warning)
                    }
                }
            }
        }
    }

    private func row(_ quote: StockQuote) -> some View {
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
                    .foregroundStyle(GainColor.of(quote.change))
                Text(quote.percentText)
                    .font(.gmMeta)
                    .foregroundStyle(GainColor.of(quote.change))
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
        }
    }
}
