import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

/// 设置：系统 insetGrouped 卡片，默认全部收起，只露一行摘要
struct SettingsView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var editing = false
    @State private var showAppearance = true
    @State private var showAssistant = false
    @State private var showVoice = false
    @State private var showPlace = false
    @State private var showData = false
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    @State private var showTavily = false
    @State private var showMemory = false
    @State private var showIFlytek = false
    @State private var showDiagnostics = false

    @State private var showVolcano = false
    @State private var scheduled = ScheduledTaskStore.shared
    @State private var volcanoAppID = ""
    @State private var volcanoToken = ""
    @State private var volcanoSaved = false
    @State private var volcanoTesting = false
    @State private var volcanoMessage: String?

    @State private var query = ""
    @State private var results: [GeocodeSuggestion] = []
    @State private var searching = false
    @State private var searchError: String?

    @State private var apiKeyDraft = ""
    @State private var hasAssistantKey = false
    @State private var tavilyDraft = ""
    @State private var hasTavilyKey = false
    @State private var memoryFacts: [AssistantMemoryFact] = []
    @State private var chatPhotoItem: PhotosPickerItem?
    @State private var testingKey = false
    @State private var keyTestResult: String?
    @State private var keyTestOK = false

    @State private var iflytekAppID = ""
    @State private var iflytekKeyDraft = ""
    @State private var iflytekSecretDraft = ""
    @State private var iflytekVoice = "x4_yezi"
    @State private var iflytekSaved = false
    @State private var iflytekMessage: String?
    @State private var speech = SpeechSpeaker()
    @StateObject private var location = LocationProvider()
    @State private var backupURL: URL?
    @State private var exportingBackup = false
    @State private var restoringBackup = false
    @State private var importingBackup = false
    @State private var backupMessage: String?
    @State private var syncingCalendar = false
    @State private var calendarMessage: String?

    var body: some View {
        NavigationStack {
            List {
                editLockSection
                notificationSection
                proactiveSection

                Group {
                    appearanceSection
                    assistantSection
                    voiceSection
                    volcanoSection
                    placeSection
                    dataSection
                }
                .disabled(!editing)
            }
            .listStyle(.insetGrouped)
            .listRowBackground(GlassSoft.glassFill)
            .listRowSeparatorTint(Theme.stroke)
            .listSectionSpacing(8)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(AppBackground())
            .onChange(of: scenePhase) { _, phase in
                // 从系统设置返回时刷新通知权限状态
                if phase == .active {
                    Task { await refreshNotificationStatus() }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: chatPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        ChatBackground.shared.save(image)
                    }
                    chatPhotoItem = nil
                }
            }
            .task {
                hasAssistantKey = KeychainStore.read(AssistantViewModel.apiKeyName) != nil
                hasTavilyKey = KeychainStore.read(AssistantViewModel.tavilyKeyName) != nil
                memoryFacts = AssistantMemory.load()
                await refreshNotificationStatus()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        // 填了 Key 直接点完成时按保存处理
                        if !apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            saveAssistantKey()
                        }
                        if !tavilyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            saveTavilyKey()
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .fileImporter(isPresented: $importingBackup, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                Task {
                    restoringBackup = true
                    defer { restoringBackup = false }
                    do {
                        let restored = try await BackupBuilder.restore(from: url, todos: todos, diary: diary)
                        backupMessage = "已恢复 \(restored.diaries) 篇日记、\(restored.todos) 条待办、\(restored.scheduledTasks) 个定时任务、\(restored.images) 张图片、\(restored.memories) 条记忆、\(restored.conversations) 段对话"
                    } catch {
                        backupMessage = FriendlyError.text(error)
                    }
                }
            case .failure(let error):
                backupMessage = FriendlyError.text(error)
            }
        }
    }

    // MARK: - 外观

    private var appearanceSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showAppearance) {
                Picker("外观", selection: settings.binding(\.appearance)) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                ChatThemeSwatches()

                PhotosPicker(selection: $chatPhotoItem, matching: .images) {
                    Label(
                        ChatBackground.shared.image == nil ? "用相册图片作聊天背景" : "换一张聊天背景",
                        systemImage: "photo"
                    )
                }

                if ChatBackground.shared.image != nil {
                    Button("移除背景图", role: .destructive) {
                        ChatBackground.shared.remove()
                    }
                }
            } label: {
                sectionLabel("外观", icon: "paintbrush", summary: settings.appearance.title)
            }
        }
    }

    // MARK: - 编辑锁

    private var editLockSection: some View {
        Section {
            Toggle(isOn: $editing) {
                Label(
                    editing ? "编辑模式已开启" : "设置已锁定",
                    systemImage: editing ? "lock.open.fill" : "lock.fill"
                )
            }
            .tint(Theme.accent)
        } footer: {
            Text(editing
                 ? "可以修改设置；关闭这个开关或离开设置页后会重新锁定。"
                 : "锁定状态只能查看，避免误触修改或清除 Key、备份、位置等设置。")
        }
    }

    // MARK: - 主动消息

    private var proactiveSection: some View {
        Section {
            NavigationLink {
                ProactiveCenterContent()
            } label: {
                sectionLabel("主动消息", icon: "bell.badge", summary: proactiveSummary)
            }
        }
    }

    private var proactiveSummary: String {
        var parts: [String] = []
        if settings.morningBrief { parts.append("早 \(clock(settings.morningMinutes))") }
        if settings.eveningBrief { parts.append("晚 \(clock(settings.eveningMinutes))") }
        if !scheduled.tasks.isEmpty { parts.append("\(scheduled.tasks.count) 个任务") }
        return parts.isEmpty ? "未开启" : parts.joined(separator: " · ")
    }

    private func clock(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    // MARK: - 助手

    private var assistantSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showAssistant) {
                HStack {
                    Text("状态")
                    Spacer()
                    Text(hasAssistantKey ? "已配置" : "未配置")
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: Space.s) {
                    SecureField(hasAssistantKey ? "已保存，可填新的覆盖" : "sk-...", text: $apiKeyDraft)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    Button("保存") { saveAssistantKey() }
                        .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)

                    Button(testingKey ? "测试中" : "测试") {
                        Task { await testAssistantKey() }
                    }
                    .disabled(testingKey || (!hasAssistantKey && apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty))
                }

                if let keyTestResult {
                    Text(keyTestResult)
                        .font(.caption)
                        .foregroundStyle(keyTestOK ? Theme.accentAlt : Theme.warning)
                }

                if hasAssistantKey {
                    Button("清除 DeepSeek Key", role: .destructive) {
                        clearAssistantKey()
                    }
                }

                HStack {
                    Text("称呼")
                    Spacer()
                    TextField("留空不称呼", text: settings.binding(\.assistantName))
                        .multilineTextAlignment(.trailing)
                        .autocorrectionDisabled()
                }

                Picker("语气", selection: settings.binding(\.assistantTone)) {
                    ForEach(AssistantTone.allCases) { tone in
                        Text(tone.title).tag(tone)
                    }
                }

                DisclosureGroup(isExpanded: $showTavily) {
                    HStack(spacing: Space.s) {
                        SecureField(hasTavilyKey ? "已保存，可填新的覆盖" : "tvly-...", text: $tavilyDraft)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Button("保存") { saveTavilyKey() }
                            .disabled(tavilyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if hasTavilyKey {
                        Button("清除 Tavily Key", role: .destructive) {
                            clearTavilyKey()
                        }
                    }
                } label: {
                    Text("联网搜索 Key")
                }

                DisclosureGroup(isExpanded: $showMemory) {
                    if memoryFacts.isEmpty {
                        Text("还没有记忆。直接说「记住我不吃辣」就会记下来。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(memoryFacts) { fact in
                            HStack(alignment: .top, spacing: Space.s) {
                                Text(fact.kind.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.accentAlt)
                                    .frame(width: 28, alignment: .leading)
                                Text(fact.text)
                                    .font(.footnote)
                                    .lineLimit(2)
                                Spacer(minLength: 0)
                                Button {
                                    AssistantMemory.remove(id: fact.id)
                                    memoryFacts = AssistantMemory.load()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("删除这条记忆")
                            }
                        }
                        Button("清除全部记忆", role: .destructive) {
                            AssistantMemory.clear()
                            memoryFacts = []
                        }
                    }
                } label: {
                    Text("记忆 \(memoryFacts.count) 条")
                }
                .onAppear { memoryFacts = AssistantMemory.load() }
            } label: {
                sectionLabel("助手", icon: "sparkles", summary: hasAssistantKey ? "已配置" : "未配置")
            }
        }
    }

    // MARK: - 语音

    private var voiceSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showVoice) {
                HStack {
                    Text("讯飞合成")
                    Spacer()
                    Text(iflytekSaved ? iflytekVoice : "系统朗读")
                        .foregroundStyle(.secondary)
                }

                Button("试听") {
                    speech.speak("你好，我是鲸鱼。今天也要好好生活。")
                }
                .disabled(!iflytekSaved)

                DisclosureGroup(isExpanded: $showIFlytek) {
                    fieldRow("APPID", text: $iflytekAppID, secure: false, placeholder: "759bf267")
                    fieldRow("APIKey", text: $iflytekKeyDraft, secure: true, placeholder: iflytekSaved ? "已保存" : "32 位字符")
                    fieldRow("APISecret", text: $iflytekSecretDraft, secure: true, placeholder: iflytekSaved ? "已保存" : "32 位字符")
                    fieldRow("发音人", text: $iflytekVoice, secure: false, placeholder: "x4_yezi")

                    HStack(spacing: Space.m) {
                        Button("保存") { saveIFlytek() }
                            .disabled(iflytekAppID.trimmingCharacters(in: .whitespaces).isEmpty)
                        if iflytekSaved {
                            Button("清除", role: .destructive) { clearIFlytek() }
                        }
                        Spacer()
                    }

                    if let iflytekMessage {
                        Text(iflytekMessage)
                            .font(.caption)
                            .foregroundStyle(Theme.accentAlt)
                    }
                } label: {
                    Text("配置讯飞语音")
                }
                .onAppear { loadIFlytek() }
            } label: {
                sectionLabel("语音", icon: "waveform", summary: iflytekSaved ? iflytekVoice : "系统朗读")
            }
        }
    }

    // MARK: - 火山实时语音

    private var volcanoSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showVolcano) {
                fieldRow("APP ID", text: $volcanoAppID, secure: false, placeholder: "控制台 APP ID")
                fieldRow("Access Token", text: $volcanoToken, secure: true, placeholder: volcanoSaved ? "已保存" : "控制台 Access Token")

                HStack(spacing: Space.m) {
                    Button("保存") { saveVolcano() }
                    if volcanoSaved {
                        Button("清除", role: .destructive) { clearVolcano() }
                    }
                    Button(volcanoTesting ? "测试中…" : "测试连接") {
                        Task { await testVolcano() }
                    }
                    .disabled(volcanoTesting)
                    Spacer()
                }

                if let volcanoMessage {
                    Text(volcanoMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.accentAlt)
                }

                Text("填好后「语音通话」走火山端到端实时语音；也可以由 Codemagic 在构建时注入。")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            } label: {
                sectionLabel(
                    "火山实时语音",
                    icon: "bolt.horizontal.circle",
                    summary: VolcanoConfig.isConfigured ? VolcanoConfig.sourceDescription : "未配置"
                )
            }
            .onAppear { loadVolcano() }
        }
    }

    private func fieldRow(_ label: String, text: Binding<String>, secure: Bool, placeholder: String) -> some View {
        HStack(spacing: Space.s) {
            Text(label)
            Spacer(minLength: Space.s)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .multilineTextAlignment(.trailing)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
        }
    }

    // MARK: - 位置

    private var notificationSection: some View {
        Section {
            HStack {
                Text("通知权限")
                Spacer()
                Text(notificationStatusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if notificationStatus == .notDetermined {
                Button("开启通知") {
                    Task {
                        _ = await DailyBriefs.requestAuthorizationIfNeeded()
                        // 刚拿到权限时，把已开启的简报和已有定时任务立刻排上
                        await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
                        await scheduled.resyncNotifications()
                        await refreshNotificationStatus()
                    }
                }
            } else if notificationStatus == .denied {
                Button("去系统设置开启通知") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        } header: {
            Text("通知")
        } footer: {
            Text("早晚简报和定时任务到点会发通知；任务结果在打开 App 后生成。")
                .font(.caption2)
        }
    }

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized: return "已允许"
        case .provisional: return "静默允许"
        case .denied: return "已拒绝"
        case .notDetermined: return "未设置"
        default: return "受限"
        }
    }

    private func refreshNotificationStatus() async {
        let status = await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
        notificationStatus = status
    }

    private var placeSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showPlace) {
                Picker("定位方式", selection: locationModeBinding) {
                    Text("实时定位").tag(true)
                    Text("搜索定位").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if settings.useCurrentLocation {
                    HStack {
                        Text("定位权限")
                        Spacer()
                        Text(locationStatusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("当前位置")
                        Spacer()
                        Text(location.location == nil ? "获取中…" : "已获取")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let error = location.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Theme.warning)
                    }

                    if location.authorizationStatus == .denied || location.authorizationStatus == .restricted {
                        Button("去系统设置开启定位") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    } else if location.authorizationStatus == .notDetermined {
                        Button("请求定位授权") {
                            location.request()
                        }
                    }

                    Text("使用设备实时定位；未授权时会退回搜索定位里选择的城市。")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                } else {
                    HStack(spacing: Space.s) {
                        TextField("搜索城市，如 上海 / Tokyo", text: $query)
                            .autocorrectionDisabled()
                            .onSubmit { Task { await searchCity() } }
                        Button("搜索") { Task { await searchCity() } }
                    }

                    if searching {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("搜索中…").font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    if let searchError {
                        Text(searchError)
                            .font(.caption)
                            .foregroundStyle(Theme.warning)
                    }

                    ForEach(results) { hit in
                        Button {
                            settings.place = hit.place
                            results = []
                            query = ""
                            hideKeyboard()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(hit.place.name)
                                    if !hit.subtitle.isEmpty {
                                        Text(hit.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                if hit.place == settings.place {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.accentAlt)
                                }
                            }
                        }
                    }

                    HStack {
                        Text("当前城市")
                        Spacer()
                        Text(settings.place.isSet ? settings.place.name : "未选择")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text("搜索城市后，天气和附近地点都会使用这个位置。")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                }
            } label: {
                sectionLabel("位置", icon: "location", summary: placeSummary)
            }
        }
    }

    private var locationModeBinding: Binding<Bool> {
        Binding(
            get: { settings.useCurrentLocation },
            set: { realtime in
                settings.useCurrentLocation = realtime
                if realtime { location.request() }
            }
        )
    }

    private var placeSummary: String {
        guard settings.useCurrentLocation else {
            return settings.place.isSet ? settings.place.name : "搜索定位"
        }
        switch location.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            return location.location == nil ? "实时定位（获取中）" : "实时定位"
        case .denied, .restricted:
            return "实时定位（未授权）"
        case .notDetermined:
            return "实时定位（待授权）"
        @unknown default:
            return "实时定位"
        }
    }

    private var locationStatusText: String {
        switch location.authorizationStatus {
        case .notDetermined: return "未请求"
        case .authorizedWhenInUse: return "使用 App 期间"
        case .authorizedAlways: return "始终"
        case .denied: return "已拒绝"
        case .restricted: return "受限制"
        @unknown default: return "未知"
        }
    }

    // MARK: - 数据与隐私

    private var dataSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showData) {
                Button {
                    Task {
                        exportingBackup = true
                        defer { exportingBackup = false }
                        backupURL = await BackupBuilder.makeFile(todos: todos.items, diary: diary.entries)
                        backupMessage = backupURL == nil ? "备份生成失败，稍后再试" : nil
                    }
                } label: {
                    Label(exportingBackup ? "正在生成备份…" : "生成备份文件", systemImage: "externaldrive")
                }
                .disabled(exportingBackup)

                if let backupURL {
                    ShareLink(item: backupURL) {
                        Label("分享备份文件", systemImage: "square.and.arrow.up")
                    }
                }

                Button {
                    backupMessage = nil
                    importingBackup = true
                } label: {
                    Label(restoringBackup ? "正在恢复备份…" : "从备份恢复", systemImage: "arrow.down.doc")
                }
                .disabled(restoringBackup)

                if let backupMessage {
                    Text(backupMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }

                Button {
                    Task { await syncTodosToCalendar() }
                } label: {
                    Label(syncingCalendar ? "正在写入日历…" : "把待办写入系统日历", systemImage: "calendar.badge.plus")
                }
                .disabled(syncingCalendar)

                if let calendarMessage {
                    Text(calendarMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }

                Text("只写入有截止时间、还没完成的待办；重复待办会写成重复事件。")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)

                Text("对话会发给 DeepSeek，联网搜索会发给 Tavily，朗读文字会发给讯飞。其余数据只留在本机。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                DisclosureGroup(isExpanded: $showDiagnostics) {
                    if FileManager.default.fileExists(atPath: AppLog.fileURL.path) {
                        ShareLink(item: AppLog.fileURL) {
                            Label("导出诊断日志", systemImage: "square.and.arrow.up")
                        }
                        Button("清空日志", role: .destructive) {
                            AppLog.clear()
                        }
                    } else {
                        Text("暂无日志")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } label: {
                    Text("诊断日志")
                }
            } label: {
                sectionLabel("数据与隐私", icon: "lock.shield", summary: "备份 · 版本 \(Self.appVersion)")
            }
        }
    }

    private static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version)（\(build)）"
    }

    // MARK: - 小件

    private func sectionLabel(_ title: String, icon: String, summary: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 22)

            Text(title)

            Spacer(minLength: Space.s)

            Text(summary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - 绑定与动作

    private func saveAssistantKey() {
        let trimmed = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let saved = KeychainStore.save(trimmed, for: AssistantViewModel.apiKeyName)
        apiKeyDraft = ""
        hasAssistantKey = saved
        keyTestOK = saved
        keyTestResult = saved ? "已保存" : "保存失败，请重试"
        if saved {
            NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
        }
    }

    private func clearAssistantKey() {
        KeychainStore.delete(AssistantViewModel.apiKeyName)
        hasAssistantKey = false
        apiKeyDraft = ""
        keyTestResult = nil
        NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
    }

    private func loadIFlytek() {
        let saved = IFlytekCredentials.load()
        iflytekAppID = KeychainStore.read("iflytek.appid") ?? saved?.appID ?? ""
        iflytekVoice = KeychainStore.read("iflytek.voice") ?? saved?.voice ?? "x4_yezi"
        iflytekSaved = saved != nil
    }

    private func saveIFlytek() {
        let appid = iflytekAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !appid.isEmpty else { return }
        KeychainStore.save(appid, for: "iflytek.appid")

        let key = iflytekKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            KeychainStore.save(key, for: "iflytek.apikey")
            iflytekKeyDraft = ""
        }

        let secret = iflytekSecretDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !secret.isEmpty {
            KeychainStore.save(secret, for: "iflytek.apisecret")
            iflytekSecretDraft = ""
        }

        let voice = iflytekVoice.trimmingCharacters(in: .whitespacesAndNewlines)
        KeychainStore.save(voice.isEmpty ? "x4_yezi" : voice, for: "iflytek.voice")

        loadIFlytek()
        iflytekMessage = iflytekSaved ? "已保存，点「试听」听听效果" : "还缺 APIKey 或 APISecret"
    }

    private func clearIFlytek() {
        ["iflytek.appid", "iflytek.apikey", "iflytek.apisecret", "iflytek.voice"].forEach(KeychainStore.delete)
        iflytekAppID = ""
        iflytekKeyDraft = ""
        iflytekSecretDraft = ""
        iflytekVoice = "x4_yezi"
        loadIFlytek()
        iflytekMessage = iflytekSaved ? "本机覆盖已清除，仍在用构建配置" : "已清除"
    }

    private func loadVolcano() {
        volcanoAppID = VolcanoConfig.appID ?? ""
        volcanoToken = ""
        volcanoSaved = VolcanoConfig.hasManualCredentials
    }

    private func saveVolcano() {
        let id = volcanoAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = volcanoToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !token.isEmpty else {
            volcanoMessage = "APP ID 和 Access Token 都要填"
            return
        }

        let saved = VolcanoConfig.save(appID: id, accessToken: token)
        volcanoToken = ""
        loadVolcano()
        volcanoMessage = saved
            ? "已保存，语音通话会优先用火山实时语音"
            : "保存失败，可能是 Keychain 不可用；可以用构建注入"
    }

    private func clearVolcano() {
        VolcanoConfig.clear()
        volcanoToken = ""
        volcanoMessage = VolcanoConfig.isConfigured
            ? "已清除手动填写，当前改用 App 内置凭证"
            : "已清除，语音通话回到原来的识别 + 朗读"
        loadVolcano()
    }

    private func testVolcano() async {
        let id = volcanoAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = volcanoToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let appID = id.isEmpty ? (VolcanoConfig.appID ?? "") : id
        let accessToken = token.isEmpty ? (VolcanoConfig.accessToken ?? "") : token
        guard !appID.isEmpty, !accessToken.isEmpty else {
            volcanoMessage = "请先填写 APP ID 和 Access Token"
            return
        }

        volcanoTesting = true
        defer { volcanoTesting = false }
        volcanoMessage = await VolcanoRealtimeService.testConnection(
            appID: appID,
            accessToken: accessToken
        )
    }

    @MainActor
    private func syncTodosToCalendar() async {
        syncingCalendar = true
        defer { syncingCalendar = false }

        guard await CalendarWriter.requestAccess() else {
            calendarMessage = "没有日历权限，请在系统设置里允许「鲸鱼」写入日历"
            return
        }

        let pending = todos.items.filter { !$0.isDone && $0.dueDate != nil }
        guard !pending.isEmpty else {
            calendarMessage = "没有带截止时间的待办"
            return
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
        calendarMessage = failed == 0
            ? "已写入 \(written) 条待办"
            : "写入 \(written) 条，失败 \(failed) 条"
    }

    private func saveTavilyKey() {
        let trimmed = tavilyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        hasTavilyKey = KeychainStore.save(trimmed, for: AssistantViewModel.tavilyKeyName)
        if hasTavilyKey {
            tavilyDraft = ""
            NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
        }
    }

    private func clearTavilyKey() {
        KeychainStore.delete(AssistantViewModel.tavilyKeyName)
        hasTavilyKey = false
        tavilyDraft = ""
        NotificationCenter.default.post(name: .assistantKeyChanged, object: nil)
    }

    private func testAssistantKey() async {
        let typed = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = typed.isEmpty ? (KeychainStore.read(AssistantViewModel.apiKeyName) ?? "") : typed
        guard !candidate.isEmpty else { return }

        testingKey = true
        keyTestResult = nil
        do {
            let reply = try await DeepSeekService.test(apiKey: candidate)
            keyTestOK = true
            keyTestResult = "连接正常：\(reply)"
        } catch {
            keyTestOK = false
            keyTestResult = (error as? DeepSeekError)?.errorDescription ?? FriendlyError.text(error)
        }
        testingKey = false
    }

    private func searchCity() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        hideKeyboard()
        searching = true
        searchError = nil
        do {
            let hits = try await WeatherService.geocode(query: text)
            results = hits
            if hits.isEmpty {
                searchError = "没有找到「\(text)」，换个写法再试"
            }
        } catch {
            results = []
            searchError = FriendlyError.text(error)
        }
        searching = false
    }
}
