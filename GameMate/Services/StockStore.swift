import Foundation
import Observation

@MainActor
@Observable
final class StockStore {
    private static let storageKey = "stock.watchlist.v1"

    private(set) var codes: [String]

    init() {
        codes = UserDefaults.standard.stringArray(forKey: Self.storageKey) ?? []
    }

    var isEmpty: Bool { codes.isEmpty }

    /// 返回 nil 表示加成功，否则是给用户看的错误
    func add(_ input: String) -> String? {
        guard let code = StockService.normalize(input) else { return StockError.badCode.errorDescription }
        guard !codes.contains(code) else { return "已经在自选里了" }
        codes.append(code)
        save()
        return nil
    }

    func remove(_ code: String) {
        codes.removeAll { $0 == code }
        save()
    }

    private func save() {
        UserDefaults.standard.set(codes, forKey: Self.storageKey)
    }
}
