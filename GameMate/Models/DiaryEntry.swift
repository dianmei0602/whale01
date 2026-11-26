import Foundation

struct DiaryEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String = ""
    var date: Date = Date()
}