import Foundation
import Observation

enum AppStoreError: LocalizedError {
    case badResponse(Int)
    case empty
    case unsupported

    var errorDescription: String? {
        switch self {
        case .badResponse(let code): return "App Store 榜单返回 \(code)"
        case .empty: return "该区域暂时没有拿到榜单数据"
        case .unsupported: return "该榜单在所选区域不可用"
        }
    }
}

enum AppStoreRankingService {
    private static let gamesGenreId = "6014"

    static func fetch(chart: AppChart, region: String) async throws -> [AppRankItem] {
        if let items = try? await fetchLegacy(chart: chart, region: region), !items.isEmpty {
            return items
        }
        if chart == .free {
            if let items = try? await fetchMarketing(region: region), !items.isEmpty {
                return items
            }
        }
        throw AppStoreError.empty
    }

    private static func fetchLegacy(chart: AppChart, region: String) async throws -> [AppRankItem] {
        let urlString = "https://itunes.apple.com/\(region)/rss/\(chart.legacyPath)/limit=50/genre=\(gamesGenreId)/json"
        guard let url = URL(string: urlString) else { throw AppStoreError.empty }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw AppStoreError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let feed = root["feed"] as? [String: Any] else {
            throw AppStoreError.empty
        }

        // 老接口在不同区域返回 feed.results 或 feed.entry，两种都要认
        var results: [[String: Any]] = []
        if let array = feed["results"] as? [[String: Any]] {
            results = array
        } else if let array = feed["entry"] as? [[String: Any]] {
            results = array
        } else if let single = feed["entry"] as? [String: Any] {
            results = [single]
        }

        if results.isEmpty { throw AppStoreError.empty }

        return results.enumerated().compactMap { index, entry in
            let name = label(entry["im:name"]) ?? ""
            guard !name.isEmpty else { return nil }
            let developer = label(entry["im:artist"]) ?? ""
            let images = entry["im:image"] as? [[String: Any]] ?? []
            let imageURL = images.last.flatMap { label($0) }.flatMap { URL(string: $0) }
            let appId = (entry["id"] as? [String: Any])?["attributes"] as? [String: Any]
            let idString = (appId?["im:id"] as? String) ?? label(entry["id"]) ?? "\(index)"
            let link = URL(string: "https://apps.apple.com/\(region)/app/id\(idString)")
            return AppRankItem(
                id: "\(region)-\(chart.rawValue)-\(idString)",
                rank: index + 1,
                name: name,
                developer: developer,
                artworkURL: imageURL,
                link: link
            )
        }
    }

    private static func fetchMarketing(region: String) async throws -> [AppRankItem] {
        guard let url = URL(string: "https://rss.applemarketingtools.com/api/v2/\(region)/apps/top-free/50/apps.json") else {
            throw AppStoreError.empty
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw AppStoreError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let feed = root["feed"] as? [String: Any],
              let results = feed["results"] as? [[String: Any]] else {
            throw AppStoreError.empty
        }

        var output: [AppRankItem] = []
        for entry in results {
            let genres = (entry["genres"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
            let isGame = genres.contains(where: { $0.localizedCaseInsensitiveContains("game") || $0.contains("游戏") })
            guard isGame else { continue }
            guard let name = entry["name"] as? String else { continue }
            let artist = entry["artistName"] as? String ?? ""
            let artwork = (entry["artworkUrl100"] as? String).flatMap { URL(string: $0) }
            let link = (entry["url"] as? String).flatMap { URL(string: $0) }
            let idString = entry["id"] as? String ?? name
            output.append(
                AppRankItem(
                    id: "\(region)-free-\(idString)",
                    rank: output.count + 1,
                    name: name,
                    developer: artist,
                    artworkURL: artwork,
                    link: link
                )
            )
            if output.count >= 50 { break }
        }
        return output
    }

    private static func label(_ value: Any?) -> String? {
        (value as? [String: Any])?["label"] as? String
    }
}

@MainActor
@Observable
final class AppRankViewModel {
    let chart: AppChart
    var items: [AppRankItem] = []
    var isLoading = false
    var errorMessage: String?
    private var loadedRegion: String = ""
    /// 只让最新一次请求的结果落地，避免切区域时旧响应后到覆盖新榜单
    private var loadToken = 0

    init(chart: AppChart) {
        self.chart = chart
    }

    func load(region: String, force: Bool = false) async {
        let sameRegion = (loadedRegion == region)
        if !force && !items.isEmpty && sameRegion { return }

        loadToken += 1
        let token = loadToken

        // 区域变了先清空，否则会顶着新区域标题显示旧区域的榜
        if !sameRegion { items = [] }

        isLoading = true
        errorMessage = nil
        defer {
            if token == loadToken { isLoading = false }
        }

        do {
            let loaded = try await AppStoreRankingService.fetch(chart: chart, region: region)
            guard token == loadToken else { return }
            items = loaded
            loadedRegion = region
            if loaded.isEmpty { errorMessage = "暂时没有拿到榜单数据" }
        } catch {
            guard token == loadToken else { return }
            errorMessage = "加载失败：\(FriendlyError.text(error))"
        }
    }
}