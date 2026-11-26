import Foundation

struct ChatMessage: Identifiable, Codable {
    enum Role: String, Codable {
        case user
        case assistant
    }

    let id = UUID()
    let role: Role
    var text: String
    var date: Date = Date()
}