import Foundation

struct ChatSource: Identifiable, Hashable, Codable {
    let title: String
    let url: URL

    var id: String { url.absoluteString }
}

/// 这一轮回答用到的网页来源，工具里登记、界面上展示
@MainActor
enum SourceRegistry {
    private(set) static var items: [ChatSource] = []

    static func reset() {
        items = []
    }

    static func add(title: String, url: URL) {
        guard !items.contains(where: { $0.url == url }) else { return }
        items.append(ChatSource(title: title.isEmpty ? (url.host ?? url.absoluteString) : title, url: url))
    }
}