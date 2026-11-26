import SwiftUI

struct StockView: View {
    @State private var store = StockStore()
    @State private var indices: [StockQuote] = []
    @State private var watchQuotes: [StockQuote] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var lastUpdated: Date?
    @State private var draft = ""
    @State private var addError: String?
    @State private var detail: StockQuote?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            marketSection
            watchSection
            addRow
        }
        .task { await reload() }
        .onChange(of: store.codes) { _, _ in
            Task { await loadWatchQuotes() }
        }
        .sheet(item: $detail) { quote in
            StockDetailView(quote: quote)
        }
    }

    // MARK: - 大盘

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
                    Text("还没有自选，下面输入 6 位代码就能加")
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
                                detail = quote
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

    private var addRow: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.s) {
                TextField("输入代码，如 600519", text: $draft)
                    .font(.gmBody)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled()
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.cardHigh)
                    )

                Button {
                    addError = store.add(draft)
                    if addError == nil { draft = "" }
                } label: {
                    Text("添加")
                        .font(.gmSection)
                        .foregroundStyle(.white)
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.s)
                        .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let addError {
                Text(addError)
                    .font(.gmMeta)
                    .foregroundStyle(.orange)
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

        await loadWatchQuotes()
    }

    private func loadWatchQuotes() async {
        guard !store.codes.isEmpty else {
            watchQuotes = []
            return
        }
        do {
            watchQuotes = try await StockService.quotes(for: store.codes)
        } catch {
            watchQuotes = []
        }
    }

    /// 中国市场习惯：红涨绿跌
    private func changeColor(_ quote: StockQuote) -> Color {
        if quote.isUp { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if quote.isDown { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.secondaryText
    }
}

// MARK: - 个股详情

struct StockDetailView: View {
    let quote: StockQuote

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    header
                    grid
                    Text("行情来自腾讯财经，可能有延迟")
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

    private var color: Color {
        if quote.isUp { return Color(red: 0.85, green: 0.22, blue: 0.20) }
        if quote.isDown { return Color(red: 0.09, green: 0.60, blue: 0.34) }
        return Theme.textPrimary
    }
}
