import Foundation
import SwiftUI

/// 把本机数据打成一份 JSON，方便换机或留底
enum BackupBuilder {
    @MainActor
    static func makeFile(todos: [TodoItem], diary: [DiaryEntry]) -> URL? {
        var root: [String: Any] = [:]
        root["version"] = 1
        root["exportedAt"] = ISO8601DateFormatter().string(from: Date())
        root["todos"] = jsonObject(todos)
        root["diary"] = jsonObject(diary)
        root["memory"] = jsonObject(AssistantMemory.load())
        root["conversations"] = conversations()

        guard let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]) else {
            return nil
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmm"
        let name = "GameMate-backup-\(formatter.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)

        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func jsonObject<T: Encodable>(_ value: T) -> Any {
        guard let data = try? JSONEncoder().encode(value),
              let object = try? JSONSerialization.jsonObject(with: data) else {
            return []
        }
        return object
    }

    private static func conversations() -> [String: Any] {
        let manager = FileManager.default
        guard let base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return [:]
        }
        let directory = base.appendingPathComponent("conversations", isDirectory: true)
        guard let files = try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return [:]
        }

        var output: [String: Any] = [:]
        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file),
               let object = try? JSONSerialization.jsonObject(with: data) {
                output[file.lastPathComponent] = object
            }
        }
        return output
    }
}
