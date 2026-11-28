import Foundation
import CoreFoundation

enum StockError: LocalizedError {
    case badCode
    case empty
    case badResponse

    var errorDescription: String? {
        switch self {
        case .badCode: return "代码不对，填 6 位数字，比如 600519"
        case .empty: return "没有拿到行情"
        case .badResponse: return "行情接口返回异常"
        }
    }
}

/// 腾讯行情接口：一次可以问多只，返回 GBK 的 `v_sh600519="1~贵州茅台~600519~..."` 文本
enum StockService {
    static let indexCodes = ["sh000001", "sz399001", "sz399006"]

    /// 600519 → sh600519，000001 → sz000001，430047 → bj430047
    static func normalize(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.count == 8,
           trimmed.hasPrefix("sh") || trimmed.hasPrefix("sz") || trimmed.hasPrefix("bj") {
            return trimmed
        }
        guard trimmed.count == 6, trimmed.allSatisfy({ $0.isNumber }) else { return nil }
        if trimmed.hasPrefix("6") || trimmed.hasPrefix("9") { return "sh" + trimmed }
        if trimmed.hasPrefix("4") || trimmed.hasPrefix("8") { return "bj" + trimmed }
        return "sz" + trimmed
    }

    static func quotes(for codes: [String]) async throws -> [StockQuote] {
        // 去重但保留调用方给的顺序（Array(Set(...)) 会把顺序打乱）
        var seen = Set<String>()
        let unique = codes.filter { !$0.isEmpty && seen.insert($0).inserted }
        guard !unique.isEmpty else { return [] }
        guard let url = URL(string: "https://qt.gtimg.cn/q=" + unique.joined(separator: ",")) else {
            throw StockError.badResponse
        }

        let data = try await HTTP.get(url, accept: "text/plain, */*", timeout: 15)
        let text = decode(data)
        guard !text.isEmpty else { throw StockError.empty }

        var result: [StockQuote] = []
        for line in text.split(separator: ";") {
            guard let equals = line.firstIndex(of: "=") else { continue }
            let key = line[line.startIndex..<equals].trimmingCharacters(in: .whitespacesAndNewlines)
            guard key.hasPrefix("v_") else { continue }
            let code = String(key.dropFirst(2))

            var payload = String(line[line.index(after: equals)...])
            payload = payload.trimmingCharacters(in: CharacterSet(charactersIn: "\"\n\r "))

            let f = payload.components(separatedBy: "~")
            guard f.count > 37, !f[1].isEmpty else { continue }

            func number(_ index: Int) -> Double {
                Double(f[index].trimmingCharacters(in: .whitespaces)) ?? 0
            }

            result.append(
                StockQuote(
                    code: code,
                    name: f[1],
                    price: number(3),
                    previousClose: number(4),
                    open: number(5),
                    high: number(33),
                    low: number(34),
                    change: number(31),
                    changePercent: number(32),
                    volume: number(36),
                    turnover: number(37),
                    time: clockText(f[30])
                )
            )
        }

        if result.isEmpty { throw StockError.empty }
        // 按请求顺序返回，方便外面一一对应
        let order = Dictionary(uniqueKeysWithValues: unique.enumerated().map { ($1, $0) })
        return result.sorted { (order[$0.code] ?? 0) < (order[$1.code] ?? 0) }
    }

    /// 最近的收盘价序列，用来画迷你走势（5 分钟一根）。
    /// 单独给一个短超时：走势是锦上添花，不能拖垮整张报价卡。
    static func trend(code: String, points: Int = 32, timeout: TimeInterval = 5) async throws -> [Double] {
        let count = max(8, min(points, 120))
        guard let url = URL(string: "https://quotes.sina.cn/cn/api/jsonp_v2.php/var%20_t=/CN_MarketDataService.getKLineData?symbol=\(code)&scale=5&ma=no&datalen=\(count)") else {
            throw StockError.badResponse
        }

        let data = try await HTTP.get(url, accept: "text/plain, */*", timeout: timeout)
        return parseTrend(decode(data))
    }

    /// jsonp 里取 close；解析不出就返回空数组，卡片自然不画线
    static func parseTrend(_ text: String) -> [Double] {
        guard let start = text.firstIndex(of: "["),
              let end = text.lastIndex(of: "]"),
              start < end else {
            return []
        }

        let json = String(text[start...end])
        guard let data = json.data(using: .utf8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }

        return rows.compactMap { row in
            if let text = row["close"] as? String { return Double(text) }
            if let number = row["close"] as? Double { return number }
            return nil
        }
    }

    /// 腾讯给的是 GBK，先按 UTF-8 试，失败再走 GB18030
    private static func decode(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8), !text.contains("\u{FFFD}") {
            return text
        }
        let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        return String(data: data, encoding: String.Encoding(rawValue: gb)) ?? ""
    }

    // MARK: - 按名字搜索

    struct SearchHit: Identifiable, Hashable {
        let code: String
        let name: String
        var id: String { code }
    }

    /// 「茅台」→ sh600519 贵州茅台
    static func search(_ keyword: String) async throws -> [SearchHit] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string: "https://smartbox.gtimg.cn/s3/?q=\(encoded)&t=all") else {
            return []
        }

        let data = try await HTTP.get(url, accept: "text/plain, */*", timeout: 15)
        let text = decode(data)

        guard let start = text.firstIndex(of: "\""), let end = text.lastIndex(of: "\""), start < end else {
            return []
        }
        let payload = String(text[text.index(after: start)..<end])
        guard !payload.isEmpty, payload != "N" else { return [] }

        var hits: [SearchHit] = []
        for row in payload.components(separatedBy: "^") {
            let parts = row.components(separatedBy: "~")
            guard parts.count >= 5, parts[4].hasPrefix("GP") else { continue }
            let market = parts[0]
            guard market == "sh" || market == "sz" || market == "bj" else { continue }
            let code = market + parts[1]
            let name = unescape(parts[2])
            guard !name.isEmpty else { continue }
            hits.append(SearchHit(code: code, name: name))
            if hits.count >= 8 { break }
        }
        return hits
    }

    /// 接口里的中文是 \uXXXX 形式
    private static func unescape(_ text: String) -> String {
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "\\",
               text.index(after: index) < text.endIndex,
               text[text.index(after: index)] == "u" {
                let hexStart = text.index(index, offsetBy: 2)
                if let hexEnd = text.index(hexStart, offsetBy: 4, limitedBy: text.endIndex),
                   let code = UInt32(text[hexStart..<hexEnd], radix: 16),
                   let scalar = Unicode.Scalar(code) {
                    result.append(Character(scalar))
                    index = hexEnd
                    continue
                }
            }
            result.append(text[index])
            index = text.index(after: index)
        }
        return result
    }

    // MARK: - 板块

    struct Sector: Identifiable, Hashable {
        let code: String
        let name: String
        let changePercent: Double
        let leaderName: String
        var id: String { code }
    }

    /// 新浪行业板块，按涨跌幅排序
    static func sectors() async throws -> [Sector] {
        guard let url = URL(string: "https://vip.stock.finance.sina.com.cn/q/view/newSinaHy.php") else {
            throw StockError.badResponse
        }
        let data = try await HTTP.get(url, accept: "text/html, */*", timeout: 20)
        let text = decode(data)

        guard let braceStart = text.firstIndex(of: "{"), let braceEnd = text.lastIndex(of: "}"), braceStart < braceEnd else {
            throw StockError.badResponse
        }
        let body = String(text[text.index(after: braceStart)..<braceEnd])

        var result: [Sector] = []
        for pair in body.components(separatedBy: "\",\"") {
            // 每段形如 "new_blhy":"new_blhy,玻璃行业,19,...,菲利华
            let cleaned = pair
                .replacingOccurrences(of: "\"", with: "")
            let fields = cleaned.components(separatedBy: ",")
            guard fields.count >= 13 else { continue }
            let code = fields[0].trimmingCharacters(in: .whitespaces)
            let name = fields[1]
            let percent = Double(fields[5]) ?? 0
            result.append(Sector(code: code, name: name, changePercent: percent, leaderName: fields[12]))
        }

        if result.isEmpty { throw StockError.badResponse }
        return result.sorted { $0.changePercent > $1.changePercent }
    }

    // MARK: - 资金流

    struct MoneyFlow {
        /// 超大单 + 大单 的净流入，单位「元」
        let mainNet: Double
        let superNet: Double
        let bigNet: Double
        let mediumNet: Double
        let smallNet: Double
    }

    /// 新浪个股资金流：r0 超大单、r1 大单、r2 中单、r3 小单
    static func moneyFlow(code: String) async throws -> MoneyFlow {
        guard let url = URL(string: "https://vip.stock.finance.sina.com.cn/quotes_service/api/json_v2.php/MoneyFlow.ssi_ssfx_flzjtj?daima=\(code)") else {
            throw StockError.badResponse
        }
        let data = try await HTTP.get(url, accept: "application/json, */*", timeout: 15)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw StockError.badResponse
        }

        func value(_ key: String) -> Double {
            switch root[key] {
            case let text as String: return Double(text) ?? 0
            case let number as Double: return number
            case let number as Int: return Double(number)
            default: return 0
            }
        }

        let superNet = value("r0_in") - value("r0_out")
        let bigNet = value("r1_in") - value("r1_out")
        let mediumNet = value("r2_in") - value("r2_out")
        let smallNet = value("r3_in") - value("r3_out")

        return MoneyFlow(
            mainNet: superNet + bigNet,
            superNet: superNet,
            bigNet: bigNet,
            mediumNet: mediumNet,
            smallNet: smallNet
        )
    }

    /// "20261126161427" → "16:14"
    private static func clockText(_ raw: String) -> String {
        guard raw.count >= 12 else { return "" }
        let start = raw.index(raw.startIndex, offsetBy: 8)
        let hour = raw[start..<raw.index(start, offsetBy: 2)]
        let minute = raw[raw.index(start, offsetBy: 2)..<raw.index(start, offsetBy: 4)]
        return "\(hour):\(minute)"
    }
}
