import Foundation
import Observation

enum SteamError: LocalizedError {
    case badResponse(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .badResponse(let code): return "Steam 返回 \(code)"
        case .empty: return "暂时没有拿到 Steam 榜单"
        }
    }
}

enum SteamService {
    static func fetchAll(region: String) async throws -> [SteamCategory: [SteamItem]] {
        var components = URLComponents(string: "https://store.steampowered.com/api/featuredcategories")
        components?.queryItems = [
            URLQueryItem(name: "cc", value: region),
            URLQueryItem(name: "l", value: "schinese")
        ]
        guard let url = components?.url else { throw SteamError.empty }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw SteamError.badResponse(http.statusCode)
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SteamError.empty
        }

        var result: [SteamCategory: [SteamItem]] = [:]
        for category in SteamCategory.allCases {
            guard let section = root[category.key] as? [String: Any],
                  let rawItems = section["items"] as? [[String: Any]] else {
                continue
            }
            var items: [SteamItem] = []
            for entry in rawItems {
                guard let id = entry["id"] as? Int, let name = entry["name"] as? String else { continue }
                let header = (entry["header_image"] as? String) ?? (entry["large_capsule_image"] as? String)
                items.append(
                    SteamItem(
                        id: id,
                        rank: items.count + 1,
                        name: name,
                        imageURL: header.flatMap { URL(string: $0) },
                        finalPrice: entry["final_price"] as? Int,
                        originalPrice: entry["original_price"] as? Int,
                        discount: entry["discount_percent"] as? Int,
                        currency: entry["currency"] as? String
                    )
                )
            }
            if !items.isEmpty { result[category] = items }
        }

        if result.isEmpty { throw SteamError.empty }
        return result
    }
}

@MainActor
@Observable
final class SteamViewModel {
    var sections: [SteamCategory: [SteamItem]] = [:]
    var selected: SteamCategory = .topSellers
    var isLoading = false
    var errorMessage: String?
    private var loadedRegion: String = ""

    var items: [SteamItem] {
        sections[selected] ?? []
    }

    func load(region: String, force: Bool = false) async {
        if isLoading { return }
        if !sections.isEmpty && !force && loadedRegion == region { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            sections = try await SteamService.fetchAll(region: region)
            loadedRegion = region
            if !sections.keys.contains(selected), let first = SteamCategory.allCases.first(where: { sections[$0] != nil }) {
                selected = first
            }
        } catch {
            errorMessage = "加载失败：\(error.localizedDescription)"
        }
    }
}