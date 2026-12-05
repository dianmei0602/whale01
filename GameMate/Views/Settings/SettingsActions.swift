import Foundation

struct AssistantKeyTestOutcome {
    let isSuccess: Bool
    let message: String
}

struct IFlytekSettingsState {
    let appID: String
    let voice: String
    let isSaved: Bool
}

struct VolcanoSettingsState {
    let appID: String
    let isSaved: Bool
}

enum SettingsActions {
    static func saveAssistantKey(_ draft: String) -> Bool {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let saved = KeychainStore.save(trimmed, for: AssistantViewModel.apiKeyName)
        if saved {
            NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
        }
        return saved
    }

    static func clearAssistantKey() {
        KeychainStore.delete(AssistantViewModel.apiKeyName)
        NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
    }

    static func saveTavilyKey(_ draft: String) -> Bool {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let saved = KeychainStore.save(trimmed, for: AssistantViewModel.tavilyKeyName)
        if saved {
            NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
        }
        return saved
    }

    static func clearTavilyKey() {
        KeychainStore.delete(AssistantViewModel.tavilyKeyName)
        NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
    }

    static func testAssistantKey(_ draft: String) async -> AssistantKeyTestOutcome? {
        let typed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = typed.isEmpty
            ? (KeychainStore.read(AssistantViewModel.apiKeyName) ?? "")
            : typed
        guard !candidate.isEmpty else { return nil }

        do {
            let reply = try await DeepSeekService.test(apiKey: candidate)
            return AssistantKeyTestOutcome(
                isSuccess: true,
                message: "连接正常：\(reply)"
            )
        } catch {
            return AssistantKeyTestOutcome(
                isSuccess: false,
                message: (error as? DeepSeekError)?.errorDescription ?? FriendlyError.text(error)
            )
        }
    }

    static func loadIFlytek() -> IFlytekSettingsState {
        let saved = IFlytekCredentials.load()
        return IFlytekSettingsState(
            appID: KeychainStore.read("iflytek.appid") ?? saved?.appID ?? "",
            voice: KeychainStore.read("iflytek.voice") ?? saved?.voice ?? "x4_yezi",
            isSaved: saved != nil
        )
    }

    static func saveIFlytek(
        appID draftAppID: String,
        apiKey draftAPIKey: String,
        apiSecret draftAPISecret: String,
        voice draftVoice: String
    ) -> Bool {
        let appID = draftAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !appID.isEmpty else { return false }
        KeychainStore.save(appID, for: "iflytek.appid")

        let apiKey = draftAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !apiKey.isEmpty {
            KeychainStore.save(apiKey, for: "iflytek.apikey")
        }

        let apiSecret = draftAPISecret.trimmingCharacters(in: .whitespacesAndNewlines)
        if !apiSecret.isEmpty {
            KeychainStore.save(apiSecret, for: "iflytek.apisecret")
        }

        let voice = draftVoice.trimmingCharacters(in: .whitespacesAndNewlines)
        KeychainStore.save(voice.isEmpty ? "x4_yezi" : voice, for: "iflytek.voice")
        return IFlytekCredentials.load() != nil
    }

    static func clearIFlytek() {
        [
            "iflytek.appid",
            "iflytek.apikey",
            "iflytek.apisecret",
            "iflytek.voice"
        ].forEach(KeychainStore.delete)
    }

    static func loadVolcano() -> VolcanoSettingsState {
        VolcanoSettingsState(
            appID: VolcanoConfig.appID ?? "",
            isSaved: VolcanoConfig.hasManualCredentials
        )
    }

    static func saveVolcano(appID: String, accessToken: String) -> Bool {
        let trimmedID = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedToken = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedToken.isEmpty else { return false }
        return VolcanoConfig.save(appID: trimmedID, accessToken: trimmedToken)
    }

    static func clearVolcano() {
        VolcanoConfig.clear()
    }

    static func testVolcano(appID: String, accessToken: String) async -> String {
        let id = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedID = id.isEmpty ? (VolcanoConfig.appID ?? "") : id
        let resolvedToken = token.isEmpty ? (VolcanoConfig.accessToken ?? "") : token
        guard !resolvedID.isEmpty, !resolvedToken.isEmpty else {
            return "请先填写 APP ID 和 Access Token"
        }

        return await VolcanoRealtimeService.testConnection(
            appID: resolvedID,
            accessToken: resolvedToken
        )
    }

    @MainActor
    static func syncTodosToCalendar(todos: TodoStore) async -> String {
        guard await CalendarWriter.requestAccess() else {
            return "没有日历权限，请在系统设置里允许「鲸鱼」写入日历"
        }

        let pending = todos.items.filter { !$0.isDone && $0.dueDate != nil }
        guard !pending.isEmpty else {
            return "没有带截止时间的待办"
        }

        var written = 0
        var failed = 0
        for item in pending {
            do {
                let identifier = try await CalendarWriter.sync(item)
                var updated = item
                updated.calendarEventID = identifier
                todos.update(updated)
                written += 1
            } catch {
                failed += 1
            }
        }
        return failed == 0
            ? "已写入 \(written) 条待办"
            : "写入 \(written) 条，失败 \(failed) 条"
    }

    static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version)（\(build)）"
    }
}
