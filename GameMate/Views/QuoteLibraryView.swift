import SwiftUI

/// 文库：所有句子按类别浏览，可搜索
struct QuoteLibraryView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var category: DailyQuote.Category?
    @State private var query = ""

    private var quotes: [DailyQuote] {
        var list = DailyQuotes.all
        if let category {
            list = list.filter { $0.category == category }
        }
        if !query.isEmpty {
            list = list.filter {
                $0.text.localizedCaseInsensitiveContains(query)
                    || $0.source.localizedCaseInsensitiveContains(query)
            }
        }
        return list
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.m) {
                    searchField
                    categoryRow

                    if quotes.isEmpty {
                        EmptyStateView(
                            icon: "text.book.closed",
                            title: "没有找到相关的句子",
                            message: "换个关键词，或者切回「全部」"
                        )
                        .card()
                    } else {
                        Text("共 \(quotes.count) 句")
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)

                        ForEach(quotes) { quote in
                            quoteCard(quote)
                        }
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .navigationTitle("文库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
            TextField("搜句子或书名", text: $query)
                .font(.gmBody)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardHigh)
        )
    }

    private var categoryRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s) {
                chip("全部", isOn: category == nil) { category = nil }
                ForEach(DailyQuote.Category.allCases) { item in
                    chip(item.rawValue, isOn: category == item) { category = item }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.gmMeta.weight(.medium))
                .foregroundStyle(isOn ? Color.white : Theme.secondaryText)
                .padding(.horizontal, Space.m)
                .padding(.vertical, 7)
                .background(Capsule().fill(isOn ? Theme.accent : Theme.cardHigh))
        }
        .buttonStyle(.plain)
    }

    private func quoteCard(_ quote: DailyQuote) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("「\(quote.text)」")
                .font(.system(size: 17, weight: .medium, design: .serif))
                .lineSpacing(6)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            HStack(spacing: Space.s) {
                Text("—— \(quote.source)")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                Spacer(minLength: 0)
                Text(quote.category.rawValue)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accentAlt)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.accentAlt.opacity(0.12)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}