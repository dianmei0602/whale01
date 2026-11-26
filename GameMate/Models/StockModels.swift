import Foundation

struct StockQuote: Identifiable, Hashable {
    /// sh600519 / sz000001 / sh000001
    let code: String
    let name: String
    let price: Double
    let previousClose: Double
    let open: Double
    let high: Double
    let low: Double
    let change: Double
    let changePercent: Double
    /// 成交量，单位「手」
    let volume: Double
    /// 成交额，单位「万元」
    let turnover: Double
    /// 行情时间，已整理成 HH:mm
    let time: String

    var id: String { code }

    var isUp: Bool { change > 0 }
    var isDown: Bool { change < 0 }

    var changeText: String {
        let sign = change > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", change))"
    }

    var percentText: String {
        let sign = changePercent > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", changePercent))%"
    }

    var priceText: String { String(format: "%.2f", price) }
}
