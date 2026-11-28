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
    @State private var showBriefWindow = false
    @State private var showTavily = false
    @State private var showMemory = false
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
            ScrollView {
                VStack(spacing: Space.m) {
                    appearanceCard
                    reminderCard
                    assistantCard
                    voiceCard
                    regionCard
                    dataCard
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .background(AppBackground())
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
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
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

    // MARK: - 卡片

    private func card<Content: View>(
        _ title: String,
        icon: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: Space.s) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint)
                    )

                Text(title)
                    .font(.system(.subheadline).weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)

                Spacer(minLength: 0)
            }

            content()
        }
        .padding(Space.m)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.card)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(tint.opacity(0.07))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(tint.opacity(0.14), lineWidth: 1)
        )
    }

    private func row<Content: View>(
        _ label: String,
        @ViewBuilder trailing: () -> Content
    ) -> some View {
        HStack(spacing: Space.s) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Space.s)
            trailing()
        }
        .frame(minHeight: 28)
    }

    // MARK: - 外观

    private var appearanceCard: some View {
        card("外观", icon: "paintbrush.fill", tint: .purple) {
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
                .font(.footnote)
                .foregroundStyle(Theme.accent)
            }

            if ChatBackground.shared.image != nil {
                Button("移除背景图", role: .destructive) {
                    ChatBackground.shared.remove()
                }
                .font(.footnote)
            }
        }
    }

    // MARK: - 提醒

    private var reminderCard: some View {
        card("提醒", icon: "bell.fill", tint: .orange) {
            row("早间简报") {
                Toggle("", isOn: briefBinding(\.morningBrief))
                    .labelsHidden()
            }
            if settings.morningBrief {
                row("时间") {
                    DatePicker("", selection: timeBinding(\.morningMinutes), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
            }

            row("晚间回顾") {
                Toggle("", isOn: briefBinding(\.eveningBrief))
                    .labelsHidden()
            }
            if settings.eveningBrief {
                row("时间") {
                    DatePicker("", selection: timeBinding(\.eveningMinutes), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
            }

            disclosureRow("问候时段", isOpen: $showBriefWindow)

            if showBriefWindow {
                Stepper("早上从 \(settings.briefMorningStart) 点开始", value: settings.binding(\.briefMorningStart), in: 0...11)
                    .font(.footnote)
                Stepper("晚上从 \(settings.briefEveningStart) 点开始", value: settings.binding(\.briefEveningStart), in: 12...23)
                    .font(.footnote)
            }
        }
    }

    // MARK: - 助手

    private var assistantCard: some View {
        card("助手", icon: "sparkles", tint: .blue) {
            row("DeepSeek") {
                Text(hasAssistantKey ? "已配置" : "未配置")
                    .font(.caption)
                    .foregroundStyle(hasAssistantKey ? Theme.accentAlt : Color.orange)
            }

            HStack(spacing: Space.s) {
                SecureField(hasAssistantKey ? "已保存，可填新的覆盖" : "sk-...", text: $apiKeyDraft)
                    .font(.footnote)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                Button("保存") { saveAssistantKey() }
                    .font(.footnote.weight(.semibold))
                    .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)

                Button(testingKey ? "测试中" : "测试") {
                    Task { await testAssistantKey() }
                }
                .font(.footnote.weight(.semibold))
                .disabled(testingKey || (!hasAssistantKey && apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty))
            }

            if let keyTestResult {
                Text(keyTestResult)
                    .font(.caption2)
                    .foregroundStyle(keyTestOK ? Theme.accentAlt : Color.orange)
            }

            row("朗读回复") {
                Toggle("", isOn: settings.binding(\.speakReplies))
                    .labelsHidden()
            }

            row("称呼") {
                TextField("留空不称呼", text: settings.binding(\.assistantName))
                    .font(.footnote)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
            }

            row("语气") {
                Picker("语气", selection: settings.binding(\.assistantTone)) {
                    ForEach(AssistantTone.allCases) { tone in
                        Text(tone.title).tag(tone)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            disclosureRow(hasTavilyKey ? "Tavily 搜索 · 已配置" : "Tavily 搜索", isOpen: $showTavily)
                .onAppear {
                    hasTavilyKey = KeychainStore.read(AssistantViewModel.tavilyKeyName) != nil
                }

            if showTavily {
                HStack(spacing: Space.s) {
                    SecureField(hasTavilyKey ? "已保存，可填新的覆盖" : "tvly-...", text: $tavilyDraft)
                        .font(.footnote)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button("保存") { saveTavilyKey() }
                        .font(.footnote.weight(.semibold))
                        .disabled(tavilyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    if hasTavilyKey {
                        Button("清除", role: .destructive) { clearTavilyKey() }
                            .font(.caption)
                    }
                }
            }

            disclosureRow("记忆 \(memoryFacts.count) 条", isOpen: $showMemory)
                .onAppear { memoryFacts = AssistantMemory.load() }

            if showMemory {
                if memoryFacts.isEmpty {
                    Text("还没有记忆。直接说「记住我不吃辣」就会记下来。")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                } else {
                    ForEach(memoryFacts) { fact in
                        HStack(alignment: .top, spacing: Space.s) {
                            Text(fact.kind.title)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Theme.accentAlt)
                                .frame(width: 28, alignment: .leading)
                            Text(fact.text)
                                .font(.footnote)
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                            Button {
                                AssistantMemory.remove(id: fact.id)
                                memoryFacts = AssistantMemory.load()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(Theme.tertiaryText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button("清除全部记忆", role: .destructive) {
                        AssistantMemory.clear()
                        memoryFacts = []
                    }
                    .font(.caption)
                }
            }
        }
    }

    // MARK: - 语音

    private var voiceCard: some View {
        card("语音", icon: "waveform", tint: .teal) {
            row("讯飞合成") {
                Text(iflytekSaved ? iflytekVoice : "未配置")
                    .font(.caption)
                    .foregroundStyle(iflytekSaved ? Theme.accentAlt : Theme.tertiaryText)
            }

            HStack(spacing: Space.m) {
                Button("试听") {
                    speech.speak("你好，我是鲸鱼。今天也要好好生活。")
                }
                .font(.footnote.weight(.semibold))
                .disabled(!iflytekSaved)

                Spacer()

                disclosureRow("配置讯飞语音", isOpen: $showIFlytek)
                    .fixedSize()
                    .onAppear { loadIFlytek() }
            }

            if showIFlytek {
                inputRow("APPID", text: $iflytekAppID, secure: false, placeholder: "759bf267")
                inputRow("APIKey", text: $iflytekKeyDraft, secure: true, placeholder: iflytekSaved ? "已保存" : "32 位字符")
                inputRow("APISecret", text: $iflytekSecretDraft, secure: true, placeholder: iflytekSaved ? "已保存" : "32 位字符")
                inputRow("发音人", text: $iflytekVoice, secure: false, placeholder: "x4_yezi")

                HStack(spacing: Space.m) {
                    Button("保存") { saveIFlytek() }
                        .font(.footnote.weight(.semibold))
                        .disabled(iflytekAppID.trimmingCharacters(in: .whitespaces).isEmpty)
                    if iflytekSaved {
                        Button("清除", role: .destructive) { clearIFlytek() }
                            .font(.caption)
                    }
                    Spacer()
                }

                if let iflytekMessage {
                    Text(iflytekMessage)
                        .font(.caption2)
                        .foregroundStyle(Theme.accentAlt)
                }
            }
        }
    }

    private func inputRow(_ label: String, text: Binding<String>, secure: Bool, placeholder: String) -> some View {
        HStack(spacing: Space.s) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Space.s)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .font(.footnote)
            .multilineTextAlignment(.trailing)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
        }
        .frame(minHeight: 28)
    }

    // MARK: - 内容与地区

    private var regionCard: some View {
        card("内容与地区", icon: "globe.asia.australia.fill", tint: .indigo) {
            disclosureRow("天气与定位 · \(settings.place.name)", isOpen: $showWeather)

            if showWeather {
                HStack(spacing: Space.s) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.tertiaryText)
                    TextField("搜索城市，如 上海 / Tokyo", text: $query)
                        .font(.footnote)
                        .autocorrectionDisabled()
                        .onSubmit { Task { await searchCity() } }
                    Button("搜索") { Task { await searchCity() } }
                        .font(.footnote.weight(.semibold))
                }

                if searching {
                    HStack(spacing: 6) {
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
                            VStack(alignment: .leading, spacing: 1) {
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

                row("当前城市") {
                    Text(settings.place.name)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.accentAlt)
                }

                row("启动时定位") {
                    Toggle("", isOn: settings.binding(\.useCurrentLocation))
                        .labelsHidden()
                }
            }

            disclosureRow("新闻关键词", isOpen: $showFeed)

            if showFeed {
                row("关键词") {
                    TextField("LLM", text: settings.binding(\.aiKeywords))
                        .font(.footnote)
                        .multilineTextAlignment(.trailing)
                        .autocorrectionDisabled()
                }
            }

            row("App Store") {
                Picker("App Store", selection: settings.binding(\.appStoreRegion)) {
                    ForEach(RegionOption.appStore) { region in
                        Text(region.name).tag(region.code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            row("Steam") {
                Picker("Steam", selection: settings.binding(\.steamRegion)) {
                    ForEach(RegionOption.steam) { region in
                        Text(region.name).tag(region.code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
        }
    }

    // MARK: - 数据与隐私

    private var dataCard: some View {
        card("数据与隐私", icon: "lock.shield.fill", tint: .green) {
            Button {
                backupURL = BackupBuilder.makeFile(todos: todos.items, diary: diary.entries)
            } label: {
                Label("生成备份文件", systemImage: "externaldrive.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)

            if let backupURL {
                ShareLink(item: backupURL) {
                    Label("分享备份文件", systemImage: "square.and.arrow.up")
                        .font(.footnote)
                }
            }

            Text("对话会发给 DeepSeek，联网搜索会发给 Tavily，朗读文字会发给讯飞。其余数据只留在本机。")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)

            disclosureRow("数据来源与日志", isOpen: $showDiagnostics)

            if showDiagnostics {
                sourceRow("天气", "Open-Meteo 天气 + 空气质量")
                sourceRow("游戏新闻", "GameSpot / PC Gamer / RPS 的 RSS")
                sourceRow("AI 资讯", "Hacker News + Hugging Face 博客")
                sourceRow("GitHub", "github.com/trending 页面解析")
                sourceRow("手游榜", "iTunes RSS（游戏分类 6014）")
                sourceRow("Steam", "Steam 商店接口")
                sourceRow("热搜", "微博实时热搜 + 知乎热榜")
                sourceRow("音乐", "本机媒体库 + 文件导入")

                if FileManager.default.fileExists(atPath: AppLog.fileURL.path) {
                    ShareLink(item: AppLog.fileURL) {
                        Label("导出诊断日志", systemImage: "square.and.arrow.up")
                            .font(.footnote)
                    }
                    Button("清空日志", role: .destructive) {
                        AppLog.clear()
                    }
                    .font(.caption)
                } else {
                    Text("暂无日志")
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            row("版本") {
                Text("1.0.0")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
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