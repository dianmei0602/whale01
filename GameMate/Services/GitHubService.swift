import Foundation
import Observation

enum GitHubError: LocalizedError {
    case badResponse(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .badResponse(let code): return "GitHub 返回 \(code)"
        case .empty: return "暂时没有拿到热门仓库"
        }
    }
}

enum GitHubService {
    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let reservedOwners: Set<String> = [
        "sponsors", "orgs", "topics", "settings", "login", "features",
        "about", "explore", "apps", "site", "collections", "trending"
    ]

    static func fetchTrending(since: String) async throws -> [TrendingRepo] {
        var components = URLComponents(string: "https://github.com/trending")
        components?.queryItems = [URLQueryItem(name: "since", value: since)]
        guard let url = components?.url else { throw GitHubError.empty }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw GitHubError.badResponse(http.statusCode)
        }

        guard let html = String(data: data, encoding: .utf8) else {
            throw GitHubError.empty
        }

        let repos = parseTrending(html)
        if repos.isEmpty {
            return try await fetchSearchFallback()
        }
        return repos
    }

    static func fetchSearchFallback() async throws -> [TrendingRepo] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let stamp = formatter.string(from: weekAgo)

        var components = URLComponents(string: "https://api.github.com/search/repositories")
        components?.queryItems = [
            URLQueryItem(name: "q", value: "created:>\(stamp) stars:>50"),
            URLQueryItem(name: "sort", value: "stars"),
            URLQueryItem(name: "order", value: "desc"),
            URLQueryItem(name: "per_page", value: "25")
        ]
        guard let url = components?.url else { throw GitHubError.empty }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw GitHubError.badResponse(http.statusCode)
        }

        struct SearchResponse: Decodable {
            struct Repo: Decodable {
                let full_name: String
                let html_url: String?
                let description: String?
                let language: String?
                let stargazers_count: Int
            }
            let items: [Repo]
        }

        let decoded = try JSONDecoder().decode(SearchResponse.self, from: data)
        return decoded.items.map { repo in
            let parts = repo.full_name.split(separator: "/")
            let owner = parts.count > 0 ? String(parts[0]) : ""
            let name = parts.count > 1 ? String(parts[1]) : repo.full_name
            return TrendingRepo(
                owner: owner,
                name: name,
                description: repo.description ?? "",
                language: repo.language,
                stars: "\(repo.stargazers_count)",
                todayStars: nil,
                url: repo.html_url.flatMap { URL(string: $0) }
            )
        }
    }

    private static func parseTrending(_ html: String) -> [TrendingRepo] {
        let articlePattern = "<article[^>]*class=\"[^\"]*Box-row[^\"]*\"[^>]*>([\\s\\S]*?)</article>"
        let chunks = allMatches(html, pattern: articlePattern)

        var repos: [TrendingRepo] = []
        var seen = Set<String>()

        for chunk in chunks {
            // 仓库名只从 <h2> 里取，否则会抓到卡片上的「赞助」等链接
            let headingHTML = firstMatch(chunk, pattern: "<h2[^>]*>([\\s\\S]*?)</h2>") ?? chunk
            guard let full = firstMatch(headingHTML, pattern: "href=\"/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)\"") else {
                continue
            }
            let ownerKey = String(full.split(separator: "/").first ?? "").lowercased()
            if Self.reservedOwners.contains(ownerKey) { continue }
            if seen.contains(full) { continue }
            seen.insert(full)

            let parts = full.split(separator: "/")
            let owner = parts.count > 0 ? String(parts[0]) : ""
            let name = parts.count > 1 ? String(parts[1]) : full

            let descriptionHTML = firstMatch(chunk, pattern: "<p[^>]*class=\"[^\"]*col-9[^\"]*\"[^>]*>([\\s\\S]*?)</p>") ?? ""
            let description = HTMLText.plain(descriptionHTML)

            let language = firstMatch(chunk, pattern: "itemprop=\"programmingLanguage\"[^>]*>([^<]+)<")

            let stars = firstMatch(chunk, pattern: "href=\"/[^\"]+/stargazers\"[^>]*>([\\s\\S]*?)</a>") ?? ""
            let starText = HTMLText.plain(stars)

            let today = firstMatch(chunk, pattern: "float-sm-right[^>]*>([\\s\\S]*?)</span>")
            var todayText: String? = nil
            if let today {
                let cleaned = HTMLText.plain(today)
                    .replacingOccurrences(of: "stars today", with: "")
                    .replacingOccurrences(of: "stars this week", with: "")
                    .replacingOccurrences(of: "stars this month", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty { todayText = cleaned }
            }

            repos.append(
                TrendingRepo(
                    owner: owner,
                    name: name,
                    description: description,
                    language: language,
                    stars: starText,
                    todayStars: todayText,
                    url: URL(string: "https://github.com/\(full)")
                )
            )
        }

        return repos
    }

    private static func allMatches(_ text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        return matches.compactMap { match in
            guard match.numberOfRanges > 1, let sub = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[sub])
        }
    }

    private static func firstMatch(_ text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let sub = Range(match.range(at: 1), in: text) else {
            return nil
        }
        let value = String(text[sub]).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

@MainActor
@Observable
final class GitHubViewModel {
    var repos: [TrendingRepo] = []
    var isLoading = false
    var errorMessage: String?
    var since: String = "daily"

    func load(since newSince: String? = nil, force: Bool = false) async {
        if let newSince { since = newSince }
        if isLoading { return }
        if !repos.isEmpty && !force && newSince == nil { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            repos = try await GitHubService.fetchTrending(since: since)
            if repos.isEmpty { errorMessage = "暂时没有拿到热门仓库" }
        } catch {
            errorMessage = "加载失败：\(error.localizedDescription)"
        }
    }
}