import Foundation
import Observation

enum NewsError: LocalizedError {
    case badURL
    case badResponse(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .badURL: return "订阅地址有误"
        case .badResponse(let code): return "数据源返回 \(code)"
        case .empty: return "暂时没有拿到内容"
        }
    }
}

final class RSSParser: NSObject, XMLParserDelegate {
    struct Entry {
        var title: String = ""
        var link: String = ""
        var summary: String = ""
        var date: Date?
        var image: String?
    }

    private var entries: [Entry] = []
    private var current = Entry()
    private var buffer = ""
    private var insideItem = false

    private static let dateFormats: [String] = [
        "EEE, dd MMM yyyy HH:mm:ss Z",
        "EEE, dd MMM yyyy HH:mm:ss zzz",
        "EEE, d MMM yyyy HH:mm:ss Z",
        "yyyy-MM-dd'T'HH:mm:ssZ",
        "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
        "yyyy-MM-dd HH:mm:ss"
    ]

    func parse(data: Data) -> [Entry] {
        entries = []
        current = Entry()
        buffer = ""
        insideItem = false
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.shouldProcessNamespaces = false
        parser.parse()
        return entries
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let name = elementName.lowercased()
        if name == "item" || name == "entry" {
            insideItem = true
            current = Entry()
        }
        buffer = ""

        if name == "link" {
            let rel = attributeDict["rel"]
            if let href = attributeDict["href"], rel == nil || rel == "alternate" {
                if current.link.isEmpty { current.link = href }
            }
        }

        if name == "enclosure", let url = attributeDict["url"] {
            let type = attributeDict["type"] ?? ""
            if type.contains("image") || current.image == nil {
                current.image = url
            }
        }

        if name == "media:content" || name == "media:thumbnail", let url = attributeDict["url"] {
            if current.image == nil { current.image = url }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let text = String(data: CDATABlock, encoding: .utf8) {
            buffer += text
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = elementName.lowercased()
        let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)

        if name == "item" || name == "entry" {
            if !current.title.isEmpty || !current.link.isEmpty {
                entries.append(current)
            }
            insideItem = false
            buffer = ""
            return
        }

        guard insideItem else { return }

        switch name {
        case "title":
            if current.title.isEmpty { current.title = HTMLText.plain(text) }
        case "link":
            if current.link.isEmpty, !text.isEmpty { current.link = text }
        case "description", "summary", "content:encoded":
            if current.summary.isEmpty {
                let plainText = HTMLText.plain(text)
                if !plainText.isEmpty { current.summary = plainText }
                if current.image == nil, let found = HTMLText.firstImageURL(in: text) {
                    current.image = found.absoluteString
                }
            }
        case "pubdate", "published", "updated", "dc:date":
            if current.date == nil { current.date = Self.parseDate(text) }
        default:
            break
        }

        buffer = ""
    }

    static func parseDate(_ text: String) -> Date? {
        if text.isEmpty { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        for format in dateFormats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }
}

enum NewsService {
    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let gameFeeds: [(url: String, source: String)] = [
        ("https://www.gamespot.com/feeds/news/", "GameSpot"),
        ("https://www.pcgamer.com/rss/", "PC Gamer"),
        ("https://www.rockpapershotgun.com/feed", "RPS")
    ]

    static func fetchGameNews() async -> [NewsItem] {
        await withTaskGroup(of: [NewsItem].self) { group in
            for feed in gameFeeds {
                group.addTask {
                    (try? await fetchFeed(urlString: feed.url, source: feed.source)) ?? []
                }
            }
            var all: [NewsItem] = []
            for await part in group {
                all.append(contentsOf: part)
            }
            return dedupeAndSort(all, limit: 60)
        }
    }

    /// 某个关键词的资讯：Hacker News 搜索，可选再挂一个 RSS 源
    static func fetchTopicNews(query: String, extraFeed: (url: String, source: String)? = nil) async throws -> [NewsItem] {
        async let hackerNews = fetchHackerNews(query: query)
        let hn = (try? await hackerNews) ?? []

        var items = hn
        if let extraFeed {
            items += (try? await fetchFeed(urlString: extraFeed.url, source: extraFeed.source)) ?? []
        }

        let merged = dedupeAndSort(items, limit: 60)
        if merged.isEmpty { throw NewsError.empty }
        return merged
    }

    static func fetchLLMNews(query: String) async throws -> [NewsItem] {
        try await fetchTopicNews(
            query: query,
            extraFeed: ("https://huggingface.co/blog/feed.xml", "Hugging Face")
        )
    }

    static func fetchNvidiaNews() async throws -> [NewsItem] {
        try await fetchTopicNews(query: "Nvidia")
    }

    static func fetchFeed(urlString: String, source: String) async throws -> [NewsItem] {
        guard let url = URL(string: urlString) else { throw NewsError.badURL }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/rss+xml, application/xml, text/xml, */*", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw NewsError.badResponse(http.statusCode)
        }

        let entries = RSSParser().parse(data: data)
        return entries.compactMap { entry in
            guard !entry.title.isEmpty else { return nil }
            var linkURL: URL? = nil
            if !entry.link.isEmpty {
                let trimmed = entry.link.trimmingCharacters(in: .whitespacesAndNewlines)
                linkURL = URL(string: trimmed)
            }
            var imageURL: URL? = nil
            if let image = entry.image {
                imageURL = URL(string: image)
            }
            return NewsItem(
                title: entry.title,
                summary: String(entry.summary.prefix(220)),
                link: linkURL,
                source: source,
                publishedAt: entry.date,
                imageURL: imageURL
            )
        }
    }

    static func fetchHackerNews(query: String) async throws -> [NewsItem] {
        var components = URLComponents(string: "https://hn.algolia.com/api/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "tags", value: "story"),
            URLQueryItem(name: "hitsPerPage", value: "40")
        ]
        guard let url = components?.url else { throw NewsError.badURL }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw NewsError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hits = root["hits"] as? [[String: Any]] else {
            throw NewsError.empty
        }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        return hits.compactMap { hit in
            guard let title = hit["title"] as? String, !title.isEmpty else { return nil }
            let objectID = hit["objectID"] as? String ?? ""
            let external = (hit["url"] as? String).flatMap { URL(string: $0) }
            let fallback = URL(string: "https://news.ycombinator.com/item?id=\(objectID)")
            let points = hit["points"] as? Int ?? 0
            let comments = hit["num_comments"] as? Int ?? 0
            var date: Date? = nil
            if let createdAt = hit["created_at"] as? String {
                date = iso.date(from: createdAt)
            }
            return NewsItem(
                title: title,
                summary: "Hacker News · \(points) 分 · \(comments) 条评论",
                link: external ?? fallback,
                source: "Hacker News",
                publishedAt: date,
                imageURL: nil
            )
        }
    }

    private static func dedupeAndSort(_ items: [NewsItem], limit: Int) -> [NewsItem] {
        let sorted = items.sorted { lhs, rhs in
            (lhs.publishedAt ?? .distantPast) > (rhs.publishedAt ?? .distantPast)
        }
        var seen = Set<String>()
        var result: [NewsItem] = []
        for item in sorted {
            let key = item.title.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            result.append(item)
            if result.count >= limit { break }
        }
        return result
    }
}

@MainActor
@Observable
final class NewsFeedViewModel {
    enum Kind {
        case games
        case llm
        case nvidia
    }

    let kind: Kind
    var items: [NewsItem] = []
    var isLoading = false
    var errorMessage: String?
    private var loadedKeywords: String = ""
    /// 只让最新一次请求的结果落地，避免快速切换时旧响应后到覆盖新内容
    private var loadToken = 0

    init(kind: Kind) {
        self.kind = kind
    }

    func load(keywords: String = "LLM", force: Bool = false) async {
        let cacheMatches: Bool
        switch kind {
        case .games, .nvidia:
            cacheMatches = true
        case .llm:
            cacheMatches = (loadedKeywords == keywords)
        }
        if !force && !items.isEmpty && cacheMatches { return }

        loadToken += 1
        let token = loadToken

        // 关键词变了先清空，否则会顶着新关键词显示旧结果
        if !cacheMatches { items = [] }

        isLoading = true
        errorMessage = nil
        defer {
            if token == loadToken { isLoading = false }
        }

        switch kind {
        case .games:
            let loaded = await NewsService.fetchGameNews()
            guard token == loadToken else { return }
            items = loaded
            loadedKeywords = keywords
            if loaded.isEmpty { errorMessage = "暂时没有获取到游戏资讯，稍后再试" }
        case .llm:
            do {
                let loaded = try await NewsService.fetchLLMNews(query: keywords)
                guard token == loadToken else { return }
                items = loaded
                loadedKeywords = keywords
            } catch {
                guard token == loadToken else { return }
                errorMessage = "加载失败：\(FriendlyError.text(error))"
            }
        case .nvidia:
            do {
                let loaded = try await NewsService.fetchNvidiaNews()
                guard token == loadToken else { return }
                items = loaded
                loadedKeywords = "nvidia"
            } catch {
                guard token == loadToken else { return }
                errorMessage = "加载失败：\(FriendlyError.text(error))"
            }
        }
    }
}