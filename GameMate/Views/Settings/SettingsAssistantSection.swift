import SwiftUI

struct SettingsAssistantDraft {
    var apiKey = ""
    var hasAssistantKey = false
    var tavilyKey = ""
    var hasTavilyKey = false
}

struct SettingsAssistantSection: View {
    @Environment(SettingsStore.self) private var settings

    @Binding var draft: SettingsAssistantDraft

    @State private var showAssistant = false
    @State private var showTavily = false
    @State private var showMemory = false
    @State private var memoryFacts: [AssistantMemoryFact] = []
    @State private var testingKey = false
    @State private var keyTestResult: String?
    @State private var keyTestOK = false
    @State private var confirmAction: DestructiveAction?

    private enum DestructiveAction: String, Identifiable {
        case clearAssistantKey
        case clearTavilyKey
        case clearMemory

        var id: String { rawValue }

        var title: String {
            switch self {
            case .clearAssistantKey: return "清除 DeepSeek Key？"
            case .clearTavilyKey: return "清除 Tavily Key？"
            case .clearMemory: return "清除全部记忆？"
            }
        }

        var message: String {
            switch self {
            case .clearAssistantKey: return "清除后需要重新填写才能继续和鲸鱼文字对话。"
            case .clearTavilyKey: return "清除后联网搜索将不可用。"
            case .clearMemory: return "所有已记住的偏好与事实会被删除，无法撤销。"
            }
        }
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $showAssistant) {
                HStack {
                    Text("状态")
                    Spacer()
                    Text(draft.hasAssistantKey ? "已配置" : "未配置")
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: Space.s) {
                    SecureField(
                        draft.hasAssistantKey ? "已保存，可填新的覆盖" : "sk-...",
                        text: $draft.apiKey
                    )
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                    Button("保存", action: saveAssistantKey)
                        .disabled(draft.apiKey.trimmingCharacters(in: .whitespaces).isEmpty)

                    Button(testingKey ? "测试中" : "测试") {
                        Task { await testAssistantKey() }
                    }
                    .disabled(
                        testingKey
                            || (!draft.hasAssistantKey
                                && draft.apiKey.trimmingCharacters(in: .whitespaces).isEmpty)
                    )
                }

                if let keyTestResult {
                    Text(keyTestResult)
                        .font(.caption)
                        .foregroundStyle(keyTestOK ? Theme.accentAlt : Theme.warning)
                }

                if draft.hasAssistantKey {
                    Button("清除 DeepSeek Key", role: .destructive) {
                        confirmAction = .clearAssistantKey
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
                        SecureField(
                            draft.hasTavilyKey ? "已保存，可填新的覆盖" : "tvly-...",
                            text: $draft.tavilyKey
                        )
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        Button("保存", action: saveTavilyKey)
                            .disabled(
                                draft.tavilyKey.trimmingCharacters(in: .whitespaces).isEmpty
                            )
                    }
                    if draft.hasTavilyKey {
                        Button("清除 Tavily Key", role: .destructive) {
                            confirmAction = .clearTavilyKey
                        }
                    }
                } label: {
                    Text("联网搜索 Key")
                }

                DisclosureGroup(isExpanded: $showMemory) {
                    memoryContent
                } label: {
                    Text("记忆 \(memoryFacts.count) 条")
                }
                .onAppear { memoryFacts = AssistantMemory.load() }
            } label: {
                SettingsSectionLabel(
                    title: "助手",
                    icon: "sparkles",
                    summary: draft.hasAssistantKey ? "已配置" : "未配置"
                )
            }
        }
        .task { reloadCredentials() }
        .alert(
            confirmAction?.title ?? "",
            isPresented: Binding(
                get: { confirmAction != nil },
                set: { if !$0 { confirmAction = nil } }
            ),
            presenting: confirmAction
        ) { action in
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) {
                switch action {
                case .clearAssistantKey:
                    clearAssistantKey()
                case .clearTavilyKey:
                    clearTavilyKey()
                case .clearMemory:
                    AssistantMemory.clear()
                    memoryFacts = []
                }
            }
        } message: { action in
            Text(action.message)
        }
    }

    @ViewBuilder
    private var memoryContent: some View {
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
                confirmAction = .clearMemory
            }
        }
    }

    private func reloadCredentials() {
        draft.hasAssistantKey = KeychainStore.read(AssistantViewModel.apiKeyName) != nil
        draft.hasTavilyKey = KeychainStore.read(AssistantViewModel.tavilyKeyName) != nil
        memoryFacts = AssistantMemory.load()
    }

    private func saveAssistantKey() {
        let saved = SettingsActions.saveAssistantKey(draft.apiKey)
        draft.apiKey = ""
        draft.hasAssistantKey = saved
        keyTestOK = saved
        keyTestResult = saved ? "已保存" : "保存失败，请重试"
    }

    private func clearAssistantKey() {
        SettingsActions.clearAssistantKey()
        draft.hasAssistantKey = false
        draft.apiKey = ""
        keyTestResult = nil
    }

    private func saveTavilyKey() {
        let saved = SettingsActions.saveTavilyKey(draft.tavilyKey)
        draft.hasTavilyKey = saved
        if saved {
            draft.tavilyKey = ""
        }
    }

    private func clearTavilyKey() {
        SettingsActions.clearTavilyKey()
        draft.hasTavilyKey = false
        draft.tavilyKey = ""
    }

    private func testAssistantKey() async {
        testingKey = true
        keyTestResult = nil
        defer { testingKey = false }
        guard let outcome = await SettingsActions.testAssistantKey(draft.apiKey) else { return }
        keyTestOK = outcome.isSuccess
        keyTestResult = outcome.message
    }
}
