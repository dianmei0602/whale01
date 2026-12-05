import Foundation

struct ChatSource: Identifiable, Hashable, Codable {
    let title: String
    let url: URL

    var id: String { url.absoluteString }
}

