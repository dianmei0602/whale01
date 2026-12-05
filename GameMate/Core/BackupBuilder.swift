import Foundation
import SwiftUI

/// 把本机数据打成一份 JSON，方便换机或留底；也负责从备份恢复。
enum BackupBuilder {
    struct ImportResult {
        let todos: Int
        let diaries: Int
        let images: Int
        let scheduledTasks: Int
        let memories: Int
        let conversations: Int
    }

    /// 后台解析出的备份内容，回到主线程后再合并进各个 Store
    private struct RestorePayload {
        let todos: [TodoItem]
        let diaries: [DiaryEntry]
        let scheduledTasks: [ScheduledTask]
        let memories: [AssistantMemoryFact]
        let conversationMetas: [ConversationMeta]
        let conversations: [UUID: [ChatMessage]]
        let images: Int
    }

    enum ImportError: LocalizedError {
        case unreadable
        case tooLarge
        case invalid(String)
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case .unreadable: return "备份文件打不开"
            case .tooLarge: return "备份文件太大，超过 300 MB"
            case .invalid(let detail): return "备份内容不完整：\(detail)"
            case .unsupportedVersion(let version): return "备份版本 \(version) 太新，当前 App 读不了"
            }
        }
    }

    @MainActor
    static func makeFile(todos: [TodoItem], diary: [DiaryEntry]) async -> URL? {
        // 主线程只取快照；图片读取、base64 和 JSON 编码放到后台，
        // 避免备份大量照片时整页卡住。
        let todosObject = jsonObject(todos)
        let diaryObject = jsonObject(diary)
        let memoryObject = jsonObject(AssistantMemory.load())
        let tasksObject = jsonObject(ScheduledTaskStore.shared.tasks)
        let imageNames = Set(diary.flatMap(\.images))

        return await Task.detached(priority: .userInitiated) { () -> URL? in
            var root: [String: Any] = [:]
            root["version"] = 3
            root["exportedAt"] = ISO8601DateFormatter().string(from: Date())
            root["todos"] = todosObject
            root["diary"] = diaryObject
            root["memory"] = memoryObject
            root["conversations"] = conversations()
            root["images"] = diaryImages(imageNames)
            root["scheduledTasks"] = tasksObject

            guard let data = try? JSONSerialization.data(
                withJSONObject: root,
                options: [.prettyPrinted, .sortedKeys]
            ) else {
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
        }.value
    }

    /// 合并恢复：只追加本地没有的 id，不覆盖现有数据。
    @MainActor
    static func restore(from url: URL, todos store: TodoStore, diary diaryStore: DiaryStore) async throws -> ImportResult {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        // 读文件、解析 JSON、解码消息和写回图片都放后台，避免大备份卡住设置页
        let payload = try await Task.detached(priority: .userInitiated) { () throws -> RestorePayload in
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               size > 300 * 1024 * 1024 {
                throw ImportError.tooLarge
            }

            guard let data = try? Data(contentsOf: url) else {
                throw ImportError.unreadable
            }
            guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw ImportError.invalid("不是 GameMate 备份文件")
            }

            let version = root["version"] as? Int ?? 1
            guard version <= 3 else {
                throw ImportError.unsupportedVersion(version)
            }

            let todoItems: [TodoItem]
            do {
                todoItems = try decode([TodoItem].self, from: root["todos"]) ?? []
            } catch {
                throw ImportError.invalid("待办数据格式不对")
            }

            let diaryEntries: [DiaryEntry]
            do {
                diaryEntries = try decode([DiaryEntry].self, from: root["diary"]) ?? []
            } catch {
                throw ImportError.invalid("日记数据格式不对")
            }

            let scheduledTasks: [ScheduledTask]
            do {
                scheduledTasks = try decode([ScheduledTask].self, from: root["scheduledTasks"]) ?? []
            } catch {
                throw ImportError.invalid("定时任务数据格式不对")
            }

            let memories = (try? decode([AssistantMemoryFact].self, from: root["memory"])) ?? []

            let conversationData = root["conversations"] as? [String: Any] ?? [:]
            var conversationMetas: [ConversationMeta] = []
            if let indexObject = conversationData["index.json"],
               let list = try? decode([ConversationMeta].self, from: indexObject) {
                conversationMetas = list
            }

            var conversations: [UUID: [ChatMessage]] = [:]
            for (name, object) in conversationData where name != "index.json" {
                guard name.hasSuffix(".json"),
                      let id = UUID(uuidString: String(name.dropLast(5))),
                      let list = try? decode([ChatMessage].self, from: object) else {
                    continue
                }
                conversations[id] = list
            }

            let images = restoreImages(root["images"] as? [String: String] ?? [:])
            return RestorePayload(
                todos: todoItems,
                diaries: diaryEntries,
                scheduledTasks: scheduledTasks,
                memories: memories,
                conversationMetas: conversationMetas,
                conversations: conversations,
                images: images
            )
        }.value

        let addedTodos = store.restore(payload.todos)
        let addedDiaries = diaryStore.restore(payload.diaries)
        let addedTasks = ScheduledTaskStore.shared.restore(payload.scheduledTasks)
        let addedMemories = AssistantMemory.merge(payload.memories)
        let addedConversations = ConversationStore.shared.importBackup(
            metas: payload.conversationMetas,
            messages: payload.conversations
        )

        return ImportResult(
            todos: addedTodos,
            diaries: addedDiaries,
            images: payload.images,
            scheduledTasks: addedTasks,
            memories: addedMemories,
            conversations: addedConversations
        )
    }

    private static func decode<T: Decodable>(_ type: T.Type, from object: Any?) throws -> T? {
        guard let object else { return nil }
        let data = try JSONSerialization.data(withJSONObject: object)
        return try JSONDecoder().decode(type, from: data)
    }

    nonisolated private static func diaryImages(_ names: Set<String>) -> [String: String] {
        var output: [String: String] = [:]
        for name in names {
            autoreleasepool {
                guard let data = try? Data(contentsOf: DiaryImageStore.url(for: name)) else { return }
                output[name] = data.base64EncodedString()
            }
        }
        return output
    }

    private static func restoreImages(_ images: [String: String]) -> Int {
        var count = 0
        for (name, base64) in images {
            guard let data = Data(base64Encoded: base64),
                  DiaryImageStore.restore(data, name: name) else { continue }
            count += 1
        }
        return count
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
