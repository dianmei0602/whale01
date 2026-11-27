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
    @State private var hasChatPhoto = ChatBackgroundStore.hasImage
    @State private var showWeather = false
    @State private var showFeed = false
    @State private var showAssistant = false
    @State private var showDiagnostics = false
    @State private var testingKey = false
    @State private var keyTestResult: String?
    @State private var keyTestOK = false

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
                    ScrollView(.horizontal) {
                        HStack(spacing: Space.m) {
                            ForEach(ChatTheme.allCases) { theme in
                                Button {
                                    settings.chatTheme = theme
                                    settings.save()
                                    ChatBackgroundStore.remove()
                                    hasChatPhoto = false
                                } label: {
                                    VStack(spacing: 5) {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: theme.colors ?? [Theme.cardHigh, Theme.card],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                            .frame(width: 54, height: 54)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(
                                                        settings.chatTheme == theme ? Theme.accent : Theme.stroke,
                                                        lineWidth: settings.chatTheme == theme ? 2 : 1
                                                    )
                                            )
                                        Text(theme.title)
                                            .font(.caption2)
                                            .foregroundStyle(settings.chatTheme == theme ? Theme.accent : Theme.secondaryText)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)

                    PhotosPicker(selection: $chatPhotoItem, matching: .images) {
                        Label(hasChatPhoto ? "换一张背景图" : "用相册里的图片做背景", systemImage: "photo")
                            .font(.footnote)
                    }

                    if hasChatPhoto {
                        Button("移除背景图", role: .destructive) {
                            ChatBackgroundStore.remove()
                            hasChatPhoto = false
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

                    Toggle("语音连续对话", isOn: settings.binding(\.continuousVoice))
                        .font(.footnote)

                    if settings.continuousVoice {
                        Text("它说完一句会自动再开麦听下一句；说话时点一下麦克风就能打断它。")
                            .font(.caption2)
                            .foregroundStyle(Theme.tertiaryText)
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
                        ChatBackgroundStore.save(image)
                        hasChatPhoto = true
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