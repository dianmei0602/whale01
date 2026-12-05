import Foundation
import SwiftUI

enum StockDetailTab: String, CaseIterable, Identifiable, Hashable {
    case overview = "概况"
    case operation = "经营"
    case holders = "股东"
    case industry = "行业"

    var id: String { rawValue }
}

enum StockDetailContent {
    static func hasContent(_ data: StockDetailData) -> Bool {
        data.company != nil
            || !data.metrics.isEmpty
            || data.business != nil
            || !data.performance.isEmpty
            || !data.events.isEmpty
            || data.shareholders != nil
            || data.industry != nil
    }
}

enum StockDetailFormat {
    static func volume(_ value: Double) -> String {
        if value >= 10_000 {
            return String(format: "%.1f万手", value / 10_000)
        }
        return String(format: "%.0f手", value)
    }

    static func turnover(_ value: Double) -> String {
        // quote.turnover 单位是万元
        if value >= 10_000 {
            return String(format: "%.2f亿", value / 10_000)
        }
        return String(format: "%.0f万", value)
    }

    static func compare(_ value: Double, unit: String) -> String {
        unit == "%" ? String(format: "%.2f%%", value) : String(format: "%.2f", value)
    }

    static func rank(_ industry: StockIndustryComparison) -> String {
        var parts: [String] = []
        if industry.capRank > 0 { parts.append("市值 #\(industry.capRank)") }
        if industry.revenueRank > 0 { parts.append("营收 #\(industry.revenueRank)") }
        if industry.profitRank > 0 { parts.append("净利 #\(industry.profitRank)") }
        return parts.joined(separator: " · ")
    }

    static func holderCount(_ count: Int) -> String {
        if count >= 10_000 {
            return String(format: "%.2f 万户", Double(count) / 10_000)
        }
        return "\(count) 户"
    }

    static func capital(_ value: Double) -> String {
        // 东方财富的注册资本单位是万元
        String(format: "%.2f 亿元", value / 10_000)
    }

    static func amount(_ value: Double) -> String {
        let sign = value < 0 ? "-" : ""
        let magnitude = abs(value)
        if magnitude >= 100_000_000 {
            return sign + String(format: "%.2f亿", magnitude / 100_000_000)
        }
        if magnitude >= 10_000 {
            return sign + String(format: "%.2f万", magnitude / 10_000)
        }
        return sign + String(format: "%.0f", magnitude)
    }

    static func money(_ value: Double) -> String {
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

    static func moneyColor(_ value: Double) -> Color {
        value == 0 ? Theme.secondaryText : GainColor.of(value)
    }
}

struct StockDetailHeaderView: View {
    let quote: StockQuote

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(quote.code.uppercased())
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                Text(quote.priceText)
                    .scaledHeroText()
                    .foregroundStyle(color)
                HStack(spacing: Space.s) {
                    Text(quote.changeText)
                    Text(quote.percentText)
                }
                .font(.gmSection)
                .foregroundStyle(color)
                .monospacedDigit()

                if !quote.time.isEmpty {
                    Text("更新于 \(quote.time)")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            StockDetailDivider()

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: Space.m),
                    GridItem(.flexible(), spacing: Space.m),
                    GridItem(.flexible(), spacing: Space.m)
                ],
                spacing: Space.m
            ) {
                statCell("今开", String(format: "%.2f", quote.open))
                statCell("昨收", String(format: "%.2f", quote.previousClose))
                statCell("最高", String(format: "%.2f", quote.high))
                statCell("最低", String(format: "%.2f", quote.low))
                statCell("成交量", StockDetailFormat.volume(quote.volume))
                statCell("成交额", StockDetailFormat.turnover(quote.turnover))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var color: Color {
        quote.isUp || quote.isDown ? GainColor.of(quote.change) : Theme.textPrimary
    }

    private func statCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
            Text(value)
                .font(.gmBody.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StockMoneyFlowCard: View {
    let flow: StockService.MoneyFlow

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("资金动向")
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(StockDetailFormat.money(flow.mainNet))
                    .font(.gmBody.weight(.bold))
                    .foregroundStyle(StockDetailFormat.moneyColor(flow.mainNet))
                    .monospacedDigit()
            }

            HStack(spacing: Space.s) {
                flowChip("超大单", flow.superNet)
                flowChip("大单", flow.bigNet)
                flowChip("中单", flow.mediumNet)
                flowChip("小单", flow.smallNet)
            }
        }
        .card()
    }

    private func flowChip(_ title: String, _ value: Double) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
            Text(StockDetailFormat.money(value))
                .font(.gmMeta.weight(.semibold))
                .foregroundStyle(StockDetailFormat.moneyColor(value))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background {
            Color.clear
                .softInset(in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

struct StockDetailTabView: View {
    let tab: StockDetailTab
    let data: StockDetailData

    @ViewBuilder
    var body: some View {
        switch tab {
        case .overview:
            if !data.events.isEmpty {
                StockEventsCard(events: data.events)
            }
            if !data.metrics.isEmpty {
                StockMetricsCard(metrics: data.metrics, report: data.metricReport)
            }
            if let company = data.company {
                StockCompanyCard(company: company)
            }
            if data.events.isEmpty && data.metrics.isEmpty && data.company == nil {
                empty("概况")
            }

        case .operation:
            if let business = data.business {
                StockBusinessCard(business: business)
            }
            if !data.performance.isEmpty {
                StockPerformanceCard(items: data.performance)
            }
            if data.business == nil && data.performance.isEmpty {
                empty("经营")
            }

        case .holders:
            if let holders = data.shareholders {
                StockShareholdersCard(holders: holders)
            } else {
                empty("股东")
            }

        case .industry:
            if let industry = data.industry {
                StockIndustryCard(industry: industry)
            } else {
                empty("行业")
            }
        }
    }

    private func empty(_ title: String) -> some View {
        Text("\(title)资料暂时没有")
            .font(.gmBody)
            .foregroundStyle(Theme.tertiaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }
}

private struct StockDetailCard<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content

    init(
        _ title: String,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(title)
                    .font(.gmSection)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .lineLimit(1)
                }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct StockEventsCard: View {
    let events: [StockEvent]

    var body: some View {
        StockDetailCard("大事提醒") {
            VStack(spacing: 0) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    HStack(alignment: .top, spacing: Space.m) {
                        Text(event.date)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.tertiaryText)
                            .monospacedDigit()
                            .frame(width: 44, alignment: .leading)
                        Text(event.title)
                            .font(.gmBody)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7)
                    if index < events.count - 1 { StockDetailDivider() }
                }
            }
        }
    }
}

private struct StockMetricsCard: View {
    let metrics: [StockMetric]
    let report: String

    var body: some View {
        StockDetailCard("主要指标", subtitle: report) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: Space.s),
                    GridItem(.flexible(), spacing: Space.s)
                ],
                spacing: Space.s
            ) {
                ForEach(metrics) { metric in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(metric.name)
                            .font(.gmMeta)
                            .foregroundStyle(Theme.secondaryText)
                        Text(metric.value)
                            .font(.gmBody.weight(.semibold))
                            .foregroundStyle(metric.change.map { GainColor.of($0) } ?? Theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background {
                        Color.clear
                            .softControl(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }
}

private struct StockCompanyCard: View {
    let company: StockCompany

    private var rows: [(String, String)] {
        [
            ("公司全称", company.name),
            ("所属行业", company.industry),
            ("成立 / 上市", [company.founded, company.listed].filter { !$0.isEmpty }.joined(separator: " / ")),
            ("董事长", company.chairman),
            ("员工", company.employees > 0 ? "\(company.employees) 人" : ""),
            ("注册资本", company.registeredCapital > 0 ? StockDetailFormat.capital(company.registeredCapital) : ""),
            ("官网", company.website)
        ].filter { !$0.1.isEmpty }
    }

    var body: some View {
        StockDetailCard("公司简介") {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    StockInfoRow(label: row.0, value: row.1)
                    if index < rows.count - 1 { StockDetailDivider() }
                }

                if !company.profile.isEmpty {
                    if !rows.isEmpty { StockDetailDivider() }
                    StockExpandableText(text: company.profile, collapsedLines: 4)
                        .padding(.top, 8)
                }
            }
        }
    }
}

private struct StockBusinessCard: View {
    let business: StockBusiness

    var body: some View {
        StockDetailCard("经营分析", subtitle: business.reportDate) {
            VStack(alignment: .leading, spacing: Space.s) {
                if !business.review.isEmpty {
                    StockExpandableText(text: business.review, collapsedLines: 5)
                }
                if !business.products.isEmpty {
                    StockSegmentBlock(title: "按产品", items: business.products)
                }
                if !business.regions.isEmpty {
                    StockSegmentBlock(title: "按地区", items: business.regions)
                }
                if !business.scope.isEmpty {
                    Text("经营范围")
                        .font(.gmMeta.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, 4)
                    StockExpandableText(text: business.scope, collapsedLines: 3)
                }
            }
        }
    }
}

private struct StockSegmentBlock: View {
    let title: String
    let items: [StockSegment]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.gmMeta.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)

            ForEach(items) { item in
                HStack(spacing: Space.s) {
                    Text(item.name)
                        .font(.gmBody)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: Space.s)
                    Text(StockDetailFormat.amount(item.income))
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                    Text(String(format: "%.1f%%", item.ratio))
                        .font(.gmMeta.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .monospacedDigit()
                        .frame(width: 52, alignment: .trailing)
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct StockPerformanceCard: View {
    let items: [StockYearPerformance]

    var body: some View {
        StockDetailCard("业绩趋势") {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .center, spacing: Space.m) {
                        HStack(spacing: 4) {
                            Text(String(item.year))
                                .font(.gmBody.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .monospacedDigit()
                            if item.isEstimate {
                                Text("E")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(Theme.accent.opacity(0.12)))
                            }
                        }
                        .frame(width: 66, alignment: .leading)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("营收 \(StockDetailFormat.amount(item.revenue))")
                                .font(.gmBody.weight(.medium))
                                .foregroundStyle(Theme.textPrimary)
                            Text("净利 \(StockDetailFormat.amount(item.profit))")
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                        }

                        Spacer(minLength: Space.s)

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(String(format: "ROE %.2f%%", item.roe))
                                .font(.gmMeta)
                                .foregroundStyle(Theme.secondaryText)
                            Text(String(format: "EPS %.2f", item.eps))
                                .font(.gmMeta)
                                .foregroundStyle(Theme.tertiaryText)
                        }
                    }
                    .padding(.vertical, 7)
                    if index < items.count - 1 { StockDetailDivider() }
                }
            }
        }
    }
}

private struct StockShareholdersCard: View {
    let holders: StockShareholderInfo

    private var rows: [(String, String)] {
        [
            ("股东户数", holders.count > 0 ? StockDetailFormat.holderCount(holders.count) : ""),
            ("较上期", holders.countChange != 0 ? String(format: "%+.2f%%", holders.countChange) : ""),
            ("筹码集中度", holders.focus),
            ("实际控制人", holders.controller),
            ("十大股东 / 其他流通", String(format: "%.2f%% / %.2f%%", holders.topRatio, holders.otherFloatRatio))
        ].filter { !$0.1.isEmpty }
    }

    var body: some View {
        StockDetailCard("股本股东") {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    StockInfoRow(label: row.0, value: row.1)
                    if index < rows.count - 1 { StockDetailDivider() }
                }

                if !holders.top.isEmpty {
                    if !rows.isEmpty { StockDetailDivider() }
                    Text("前五大流通股东")
                        .font(.gmMeta.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, 8)

                    ForEach(Array(holders.top.enumerated()), id: \.element.id) { index, holder in
                        HStack(alignment: .top, spacing: Space.s) {
                            Text("\(index + 1)")
                                .font(.gmMeta)
                                .foregroundStyle(Theme.tertiaryText)
                                .frame(width: 16, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(holder.name)
                                    .font(.gmBody)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                if !holder.change.isEmpty {
                                    Text(holder.change)
                                        .font(.gmMeta)
                                        .foregroundStyle(Theme.tertiaryText)
                                }
                            }
                            Spacer(minLength: Space.s)
                            Text(String(format: "%.2f%%", holder.ratio))
                                .font(.gmBody.weight(.medium))
                                .foregroundStyle(Theme.textPrimary)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 6)
                        if index < holders.top.count - 1 { StockDetailDivider() }
                    }
                }
            }
        }
    }
}

private struct StockIndustryCard: View {
    let industry: StockIndustryComparison

    var body: some View {
        StockDetailCard("行业对比", subtitle: industry.industry) {
            VStack(spacing: 0) {
                StockCompareRow(
                    label: "市盈率",
                    stock: industry.pe,
                    average: industry.industryPE,
                    unit: ""
                )
                StockDetailDivider()
                StockCompareRow(
                    label: "市净率",
                    stock: industry.pb,
                    average: industry.industryPB,
                    unit: ""
                )
                StockDetailDivider()
                StockCompareRow(
                    label: "ROE",
                    stock: industry.roe,
                    average: industry.industryROE,
                    unit: "%"
                )
                StockDetailDivider()
                StockCompareRow(
                    label: "净利率",
                    stock: industry.netMargin,
                    average: industry.industryNetMargin,
                    unit: "%"
                )

                if industry.capRank > 0 || industry.revenueRank > 0 || industry.profitRank > 0 {
                    StockDetailDivider()
                    HStack(spacing: Space.s) {
                        Text("行业排名")
                            .font(.gmBody)
                            .foregroundStyle(Theme.secondaryText)
                        Spacer(minLength: Space.s)
                        Text(StockDetailFormat.rank(industry))
                            .font(.gmMeta.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 8)
                }

                if !industry.peers.isEmpty {
                    StockDetailDivider()
                    Text("同业对比")
                        .font(.gmMeta.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, 8)

                    ForEach(Array(industry.peers.enumerated()), id: \.element.id) { index, peer in
                        HStack(alignment: .center, spacing: Space.s) {
                            Text(peer.name)
                                .font(.gmBody)
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: Space.s)
                            VStack(alignment: .trailing, spacing: 1) {
                                Text("市值 \(StockDetailFormat.amount(peer.marketCap))")
                                    .font(.gmMeta)
                                    .foregroundStyle(Theme.secondaryText)
                                    .monospacedDigit()
                                Text("净利 \(StockDetailFormat.amount(peer.profit))")
                                    .font(.gmMeta)
                                    .foregroundStyle(Theme.tertiaryText)
                                    .monospacedDigit()
                            }
                        }
                        .padding(.vertical, 6)
                        if index < industry.peers.count - 1 { StockDetailDivider() }
                    }
                }
            }
        }
    }
}

private struct StockCompareRow: View {
    let label: String
    let stock: Double
    let average: Double
    let unit: String

    var body: some View {
        HStack(spacing: Space.s) {
            Text(label)
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
            Spacer(minLength: Space.s)
            Text(StockDetailFormat.compare(stock, unit: unit))
                .font(.gmBody.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text("行业 \(StockDetailFormat.compare(average, unit: unit))")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
    }
}

private struct StockInfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text(label)
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
            Spacer(minLength: Space.m)
            Text(value)
                .font(.gmBody.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 7)
    }
}

private struct StockDetailDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.stroke.opacity(0.5))
            .frame(height: 1)
            .padding(.leading, Space.l)
    }
}

private struct StockExpandableText: View {
    let text: String
    let collapsedLines: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(.gmBody)
                .foregroundStyle(Theme.secondaryText)
                .lineSpacing(3)
                .lineLimit(expanded ? nil : collapsedLines)
                .fixedSize(horizontal: false, vertical: true)

            Button(expanded ? "收起" : "展开") {
                GMMotion.run(GMMotion.snappy, reduceMotion: reduceMotion) {
                    expanded.toggle()
                }
            }
            .font(.gmMeta.weight(.semibold))
            .foregroundStyle(Theme.accent)
        }
    }
}
