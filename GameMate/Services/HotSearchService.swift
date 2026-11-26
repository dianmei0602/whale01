import Foundation
import Observation

enum HotSearchError: LocalizedError {
    case badResponse(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .badResponse(let code): return "热搜接口返回 \(code)"
        case .empty: return "暂时没有拿到热搜数据"
        }
    }
}

enum HotSearchService {
    private static let browserUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    static func fetch(_ source: HotSource) async throws -> [HotTopic] {
        switch source {
        case .weibo: return try await fetchWeibo()
        case .zhihu: return try await fetchZhihu()
        }
    }

    // MARK: - 微博

    private static func fetchWeibo() async throws -> [HotTopic] {
        guard let url = URL(string: "https://weibo.com/ajax/side/hotSearch") else {
            throw HotSearchError.empty
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://weibo.com/", forHTTPHeaderField: "Referer")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw HotSearchError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = root["data"] as? [String: Any],
              let realtime = payload["realtime"] as? [[String: Any]] else {
            throw HotSearchError.empty
        }

        var topics: [HotTopic] = []
        for item in realtime {
            guard let word = item["word"] as? String, !word.isEmpty else { continue }
            let heat = item["num"] as? Int ?? 0
            let label = (item["label_name"] as? String) ?? ""
            let scheme = (item["word_scheme"] as? String) ?? word
            let query = scheme.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            topics.append(
                HotTopic(
                    id: "weibo-\(topics.count)-\(word)",
                    rank: topics.count + 1,
                    title: word,
                    detail: heat > 0 ? "\(formatHeat(heat)) 热度" : "",
                    badge: label.isEmpty ? nil : label,
                    link: URL(string: "https://s.weibo.com/weibo?q=\(query)")
                )
            )
            if topics.count >= 50 { break }
        }

        if topics.isEmpty { throw HotSearchError.empty }
        return topics
    }

    // MARK: - 知乎

    private static func fetchZhihu() async throws -> [HotTopic] {
        guard let url = URL(string: "https://api.zhihu.com/topstory/hot-lists/total?limit=50") else {
            throw HotSearchError.empty
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw HotSearchError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["data"] as? [[String: Any]] else {
            throw HotSearchError.empty
        }

        var topics: [HotTopic] = []
        for item in list {
            guard let target = item["target"] as? [String: Any],
                  let title = target["title"] as? String,
                  !title.isEmpty else { continue }

            let detail = (item["detail_text"] as? String) ?? ""
            let rawURL = (target["url"] as? String) ?? ""
            let labelType = (item["card_label"] as? [String: Any])?["type"] as? String
            topics.append(
                HotTopic(
                    id: "zhihu-\(topics.count)-\(title)",
                    rank: topics.count + 1,
                    title: title,
                    detail: detail,
                    badge: badgeText(for: labelType),
                    link: webURL(fromAPIURL: rawURL)
                )
            )
            if topics.count >= 50 { break }
        }

        if topics.isEmpty { throw HotSearchError.empty }
        return topics
    }

    private static func badgeText(for type: String?) -> String? {
        switch type {
        case "boiling": return "沸"
        case "new": return "新"
        case "hot": return "热"
        case "trending": return "升"
        default: return nil
        }
    }

    private static func webURL(fromAPIURL raw: String) -> URL? {
        if raw.contains("/questions/") {
            let web = raw.replacingOccurrences(of: "api.zhihu.com/questions/", with: "www.zhihu.com/question/")
            return URL(string: web)
        }
        if raw.contains("/articles/") {
            let identifier = raw.components(separatedBy: "/").last ?? ""
            return URL(string: "https://zhuanlan.zhihu.com/p/\(identifier)")
        }
        return URL(string: raw)
    }

    private static func formatHeat(_ value: Int) -> String {
        if value >= 100_000_000 {
            return String(format: "%.1f亿", Double(value) / 100_000_000)
        }
        if value >= 10_000 {
            return String(format: "%.1f万", Double(value) / 10_000)
        }
        return "\(value)"
    }
}

@MainActor
@Observable
final class HotListViewModel {
    let source: HotSource
    var topics: [HotTopic] = []
    var isLoading = false
    var errorMessage: String?

    init(source: HotSource) {
        self.source = source
    }

    func load(force: Bool = false) async {
        if isLoading { return }
        if !topics.isEmpty && !force { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            topics = try await HotSearchService.fetch(source)
            if topics.isEmpty { errorMessage = "暂时没有拿到热搜数据" }
        } catch {
            errorMessage = "加载失败：\(error.localizedDescription)"
        }
    }
}