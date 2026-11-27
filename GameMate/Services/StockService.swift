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

    /// 腾讯给的是 GBK，先按 UTF-8 试，失败再走 GB18030
    private static func decode(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8), !text.contains("\u{FFFD}") {
            return text
        }
        let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        return String(data: data, encoding: String.Encoding(rawValue: gb)) ?? ""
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
