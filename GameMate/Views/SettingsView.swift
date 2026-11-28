import SwiftUI
import PhotosUI
import UIKit

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(\.dismiss) private var dismiss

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
    @State private var showWeather = false
    @State private var showFeed = false
    @State private var showAssistant = false
    @State private var showDiagnostics = false
    @State private var testingKey = false
    @State private var keyTestResult: String?
    @State private var keyTestOK = false

    @State private var iflytekAppID = ""
    @State private var iflytekKeyDraft = ""
    @State private var iflytekSecretDraft = ""
    @State private var iflytekVoice = "x4_yezi"
    @State private var iflytekSaved = false
    @State private var iflytekMessage: String?
    @State private var showIFlytek = false
    @State private var speech = SpeechSpeaker()
    @State private var backupURL: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("外观", selection: settings.binding(\.appearance)) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("外观")
                } footer: {
                    Text("默认跟随系统的浅色/深色。")
                        .font(.caption2)
                }

                Section {
                    ChatThemeSwatches()

                    PhotosPicker(selection: $chatPhotoItem, matching: .images) {
                        Label(
                            ChatBackground.shared.image == nil ? "用相册里的图片做背景" : "换一张背景图",
                            systemImage: "photo"
                        )
                        .font(.footnote)
                    }

                    if ChatBackground.shared.image != nil {
                        Button("移除背景图", role: .destructive) {
                            ChatBackground.shared.remove()
                        }
                        .font(.footnote)
                    }
                } header: {
                    Text("聊天背景")
                } footer: {
                    Text("只影响助手页。选颜色会用纯色渐变，跟系统深浅色无关；选图片会盖在上面。")
                        .font(.caption2)
                }

                Section {
                    Toggle("早间简报", isOn: briefBinding(\.morningBrief))
                        .font(.footnote)
                    if settings.morningBrief {
                        DatePicker("时间", selection: timeBinding(\.morningMinutes), displayedComponents: .hourAndMinute)
                            .font(.footnote)
                    }
                    Toggle("晚间回顾", isOn: briefBinding(\.eveningBrief))
                        .font(.footnote)
                    if settings.eveningBrief {
                        DatePicker("时间", selection: timeBinding(\.eveningMinutes), displayedComponents: .hourAndMinute)
                            .font(.footnote)
                    }
                } header: {
                    Text("主动提醒")
                } footer: {
                    Text("安静地提醒一次，不打扰。文案在你打开 App 时按当时的数据生成——一整天没打开的话，条数会停在最后一次打开时。")
                        .font(.caption2)
                }

                Section {
                    disclosureRow("天气与定位", isOpen: $showWeather)

                    if showWeather {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.tertiaryText)
                        TextField("搜索城市，如 上海 / Tokyo", text: $query)
                            .autocorrectionDisabled()
                            .onSubmit {
                                Task { await searchCity() }
                            }
                        Button("搜索") {
                            Task { await searchCity() }
                        }
                        .font(.footnote.weight(.semibold))
                    }

                    if searching {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("搜索中…").font(.caption).foregroundStyle(Theme.tertiaryText)
                        }
                    }

                    if let searchError {
                        Text(searchError)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    ForEach(results) { hit in
                        Button {
                            settings.place = hit.place
                            settings.save()
                            results = []
                            query = ""
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(hit.place.name)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(Theme.textPrimary)
                                    if !hit.subtitle.isEmpty {
                                        Text(hit.subtitle)
                                            .font(.caption2)
                                            .foregroundStyle(Theme.tertiaryText)
                                    }
                                }
                                Spacer()
                                if hit.place == settings.place {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.accentAlt)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    HStack {
                        Text("当前城市")
                            .font(.footnote)
                        Spacer()
                        Text(settings.place.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accentAlt)
                    }

                    Toggle("启动时尝试获取当前定位", isOn: settings.binding(\.useCurrentLocation))
                        .font(.footnote)
                    }
                }

                Section {
                    disclosureRow("新闻与关键词", isOpen: $showFeed)

                    if showFeed {
                    HStack {
                        Text("新闻关键词")
                            .font(.footnote)
                        Spacer()
                        TextField("LLM", text: settings.binding(\.aiKeywords))
                            .font(.footnote)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                    }
                    }
                }

                Section {
                    disclosureRow("AI 助手", isOpen: $showAssistant)

                    if showAssistant {
                    HStack {
                        Text("API Key")
                            .font(.footnote)
                        Spacer()
                        SecureField(hasAssistantKey ? "已保存，可填新的覆盖" : "sk-...", text: $apiKeyDraft)
                            .font(.footnote)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }

                    HStack(spacing: Space.m) {
                        Button("保存") {
                            saveAssistantKey()
                        }
                        .font(.footnote.weight(.semibold))
                        .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)

                        Button(testingKey ? "测试中…" : "测试连接") {
                            Task { await testAssistantKey() }
                        }
                        .font(.footnote.weight(.semibold))
                        .disabled(testingKey || (!hasAssistantKey && apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty))

                        Spacer()

                        if hasAssistantKey {
                            Button("清除", role: .destructive) {
                                clearAssistantKey()
                            }
                            .font(.footnote)
                        }
                    }

                    if let keyTestResult {
                        Text(keyTestResult)
                            .font(.caption2)
                            .foregroundStyle(keyTestOK ? Theme.accentAlt : Color.orange)
                    }

                    Toggle("朗读助手回复", isOn: settings.binding(\.speakReplies))
                        .font(.footnote)

                    Stepper(
                        "早上问候从 \(settings.briefMorningStart) 点开始",
                        value: settings.binding(\.briefMorningStart),
                        in: 0...11
                    )
                    .font(.footnote)

                    Stepper(
                        "晚间问候从 \(settings.briefEveningStart) 点开始",
                        value: settings.binding(\.briefEveningStart),
                        in: 12...23
                    )
                    .font(.footnote)

                    HStack {
                        Text("Tavily Key")
                            .font(.footnote)
                        Spacer()
                        SecureField(hasTavilyKey ? "已保存，可填新的覆盖" : "tvly-...", text: $tavilyDraft)
                            .font(.footnote)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }

                    HStack(spacing: Space.m) {
                        Button("保存") {
                            saveTavilyKey()
                        }
                        .font(.footnote.weight(.semibold))
                        .disabled(tavilyDraft.trimmingCharacters(in: .whitespaces).isEmpty)

                        Spacer()

                        if hasTavilyKey {
                            Button("清除", role: .destructive) {
                                clearTavilyKey()
                            }
                            .font(.footnote)
                        }
                    }

                    HStack {
                        Text("怎么称呼你")
                            .font(.footnote)
                        Spacer()
                        TextField("留空就不称呼", text: settings.binding(\.assistantName))
                            .font(.footnote)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("语气")
                            .font(.footnote)
                        Picker("语气", selection: settings.binding(\.assistantTone)) {
                            ForEach(AssistantTone.allCases) { tone in
                                Text(tone.title).tag(tone)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if memoryFacts.isEmpty {
                        Text("助手还没有记住任何信息，你可以直接说「记住我不吃辣」")
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                    } else {
                        ForEach(memoryFacts) { fact in
                            HStack(alignment: .top, spacing: Space.s) {
                                Text(fact.kind.title)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.accentAlt)
                                    .frame(width: 30, alignment: .leading)
                                Text(fact.text)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(2)
                            }
                            .swipeActions {
                                Button("删除", role: .destructive) {
                                    AssistantMemory.remove(id: fact.id)
                                    memoryFacts = AssistantMemory.load()
                                }
                            }
                        }
                        Button("清除记忆", role: .destructive) {
                            AssistantMemory.clear()
                            memoryFacts = []
                        }
                        .font(.footnote)
                    }
                    }
                }

                Section {
                    disclosureRow("讯飞语音", isOpen: $showIFlytek)
                        .onAppear { loadIFlytek() }

                    if showIFlytek {
                        HStack {
                            Text("状态")
                                .font(.footnote)
                            Spacer()
                            Text(iflytekSaved ? "已配置 · \(iflytekVoice)" : "未配置")
                                .font(.footnote)
                                .foregroundStyle(iflytekSaved ? Theme.accentAlt : Theme.tertiaryText)
                        }

                        HStack {
                            Text("APPID")
                                .font(.footnote)
                            Spacer()
                            TextField("759bf267", text: $iflytekAppID)
                                .font(.footnote)
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        HStack {
                            Text("APIKey")
                                .font(.footnote)
                            Spacer()
                            SecureField(iflytekSaved ? "已保存，可填新的覆盖" : "32 位字符", text: $iflytekKeyDraft)
                                .font(.footnote)
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        HStack {
                            Text("APISecret")
                                .font(.footnote)
                            Spacer()
                            SecureField(iflytekSaved ? "已保存，可填新的覆盖" : "32 位字符", text: $iflytekSecretDraft)
                                .font(.footnote)
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        HStack {
                            Text("发音人")
                                .font(.footnote)
                            Spacer()
                            TextField("x4_yezi", text: $iflytekVoice)
                                .font(.footnote)
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        HStack(spacing: Space.m) {
                            Button("保存") { saveIFlytek() }
                                .font(.footnote.weight(.semibold))
                                .disabled(iflytekAppID.trimmingCharacters(in: .whitespaces).isEmpty)

                            Button("试听") {
                                speech.speak("你好，我是鲸鱼。今天也要好好生活。")
                            }
                            .font(.footnote.weight(.semibold))
                            .disabled(!iflytekSaved)

                            Spacer()

                            if iflytekSaved {
                                Button("清除", role: .destructive) { clearIFlytek() }
                                    .font(.footnote)
                            }
                        }

                        if let iflytekMessage {
                            Text(iflytekMessage)
                                .font(.caption2)
                                .foregroundStyle(Theme.accentAlt)
                        }

                        Text("密钥只存本机 Keychain；构建时也可以用 Codemagic 的 iflytek 分组注入。填好后助手朗读会走讯飞合成。")
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                    }
                }

                Section {
                    Text("对话会发给 DeepSeek 生成回答；联网搜索会发给 Tavily；点朗读时文字会发给讯飞。待办、日记和对话记录只保存在这台手机上。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)

                    Button("生成备份文件") {
                        backupURL = BackupBuilder.makeFile(todos: todos.items, diary: diary.entries)
                    }
                    .font(.footnote.weight(.semibold))

                    if let backupURL {
                        ShareLink(item: backupURL) {
                            Label("分享备份文件", systemImage: "square.and.arrow.up")
                                .font(.footnote)
                        }
                    }

                    Text("备份包含待办、日记、长期记忆和全部对话，JSON 格式，可以直接存到「文件」或发给别的设备。")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                } header: {
                    Text("隐私与数据")
                }

                Section("榜单区域") {
                    Picker("App Store", selection: settings.binding(\.appStoreRegion)) {
                        ForEach(RegionOption.appStore) { region in
                            Text(region.name).tag(region.code)
                        }
                    }
                    .font(.footnote)

                    Picker("Steam", selection: settings.binding(\.steamRegion)) {
                        ForEach(RegionOption.steam) { region in
                            Text(region.name).tag(region.code)
                        }
                    }
                    .font(.footnote)
                }

                Section {
                    disclosureRow("数据来源", isOpen: $showDiagnostics)

                    if showDiagnostics {
                    sourceRow("天气", "Open-Meteo 天气 + 空气质量，免费无需 Key")
                    sourceRow("游戏新闻", "GameSpot / PC Gamer / RPS 的 RSS")
                    sourceRow("AI 资讯", "Hacker News 搜索 API + Hugging Face 博客")
                    sourceRow("GitHub", "github.com/trending 页面解析")
                    sourceRow("手游榜", "iTunes RSS（游戏分类 6014）")
                    sourceRow("Steam", "Steam 商店 featuredcategories 接口")
                    sourceRow("热搜", "微博实时热搜 + 知乎热榜接口")
                    sourceRow("音乐", "本机媒体库 + 文件导入")
                    }
                }

                Section {
                    if showDiagnostics {
                    if FileManager.default.fileExists(atPath: AppLog.fileURL.path) {
                        ShareLink(item: AppLog.fileURL) {
                            Label("导出诊断日志", systemImage: "square.and.arrow.up")
                                .font(.footnote)
                        }
                        Button("清空日志", role: .destructive) {
                            AppLog.clear()
                        }
                        .font(.footnote)
                    } else {
                        Text("暂无日志")
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
                    }
                    }
                }

                Section {
                    HStack {
                        Text("版本")
                            .font(.footnote)
                        Spacer()
                        Text("1.0.0")
                            .font(.footnote)
                            .foregroundStyle(Theme.tertiaryText)
                    }
                } header: {
                    Text("关于")
                }
            }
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
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                hasAssistantKey = KeychainStore.read(AssistantViewModel.apiKeyName) != nil
                hasTavilyKey = KeychainStore.read(AssistantViewModel.tavilyKeyName) != nil
                memoryFacts = AssistantMemory.load()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        // 输入了 Key 却直接点完成时，按用户意图保存，而不是静默丢弃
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
    }

    private func sourceRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.footnote.weight(.medium))
            Text(detail)
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
        .padding(.vertical, 1)
    }

    private func disclosureRow(_ title: String, isOpen: Binding<Bool>) -> some View {
        Button {
            withAnimation(.snappy) { isOpen.wrappedValue.toggle() }
        } label: {
            HStack {
                Text(title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .rotationEffect(.degrees(isOpen.wrappedValue ? 180 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func briefBinding(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Bool>) -> Binding<Bool> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { newValue in
                settings[keyPath: keyPath] = newValue
                settings.save()
                Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
            }
        )
    }

    /// 提醒时间存成「一天里的第几分钟」，界面上用 DatePicker 表示
    private func timeBinding(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Int>) -> Binding<Date> {
        Binding(
            get: {
                let minutes = settings[keyPath: keyPath]
                return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
            },
            set: { newValue in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                settings[keyPath: keyPath] = (components.hour ?? 8) * 60 + (components.minute ?? 0)
                settings.save()
                Task { await DailyBriefs.sync(todos: todos, diary: diary, settings: settings) }
            }
        )
    }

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

    // MARK: - 讯飞语音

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
        searching = true
        searchError = nil
        do {
            results = try await WeatherService.geocode(query: text)
        } catch {
            results = []
            searchError = FriendlyError.text(error)
        }
        searching = false
    }
}