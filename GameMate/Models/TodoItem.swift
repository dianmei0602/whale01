import Foundation
import SwiftUI

struct TodoItem: Identifiable, Codable, Hashable {
    enum Priority: Int, Codable, CaseIterable, Identifiable {
        case low = 0
        case normal = 1
        case high = 2

        var id: Int { rawValue }

        var label: String {
            switch self {
            case .low: return "低"
            case .normal: return "普通"
            case .high: return "紧急"
            }
        }
    }

    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var isDone: Bool = false
    var dueDate: Date? = nil
    var priority: Priority = .normal
    var createdAt: Date = Date()
    var completedAt: Date? = nil

    var isOverdue: Bool {
        guard let dueDate, !isDone else { return false }
        return dueDate < Date()
    }
}

extension TodoItem.Priority {
    var color: Color {
        switch self {
        case .low: return Color(red: 0.36, green: 0.72, blue: 1.0)
        case .normal: return Theme.accent
        case .high: return Color(red: 1.0, green: 0.36, blue: 0.55)
        }
    }
}