import SwiftUI

struct SettingsIFlytekSection: View {
    @State private var showVoice = false
    @State private var showIFlytek = false
    @State private var iflytekAppID = ""
    @State private var iflytekKeyDraft = ""
    @State private var iflytekSecretDraft = ""
    @State private var iflytekVoice = "x4_yezi"
    @State private var iflytekSaved = false
    @State private var iflytekMessage: String?
    @State private var confirmClearIFlytek = false
    @State private var speech = SpeechSpeaker()

    var body: some View {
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
                    SettingsFieldRow(
                        label: "APPID",
                        text: $iflytekAppID,
                        secure: false,
                        placeholder: "759bf267"
                    )
                    SettingsFieldRow(
                        label: "APIKey",
                        text: $iflytekKeyDraft,
                        secure: true,
                        placeholder: iflytekSaved ? "已保存" : "32 位字符"
                    )
                    SettingsFieldRow(
                        label: "APISecret",
                        text: $iflytekSecretDraft,
                        secure: true,
                        placeholder: iflytekSaved ? "已保存" : "32 位字符"
                    )
                    SettingsFieldRow(
                        label: "发音人",
                        text: $iflytekVoice,
                        secure: false,
                        placeholder: "x4_yezi"
                    )

                    HStack(spacing: Space.m) {
                        Button("保存", action: saveIFlytek)
                            .disabled(
                                iflytekAppID.trimmingCharacters(in: .whitespaces).isEmpty
                            )
                        if iflytekSaved {
                            Button("清除", role: .destructive) {
                                confirmClearIFlytek = true
                            }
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
                SettingsSectionLabel(
                    title: "语音",
                    icon: "waveform",
                    summary: iflytekSaved ? iflytekVoice : "系统朗读"
                )
            }
        }
        .alert("清除讯飞语音配置？", isPresented: $confirmClearIFlytek) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive, action: clearIFlytek)
        } message: {
            Text("清除后将回退到系统朗读或内置配置。")
        }
    }

    private func loadIFlytek() {
        let state = SettingsActions.loadIFlytek()
        iflytekAppID = state.appID
        iflytekVoice = state.voice
        iflytekSaved = state.isSaved
    }

    private func saveIFlytek() {
        guard !iflytekAppID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        let saved = SettingsActions.saveIFlytek(
            appID: iflytekAppID,
            apiKey: iflytekKeyDraft,
            apiSecret: iflytekSecretDraft,
            voice: iflytekVoice
        )
        if !iflytekKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            iflytekKeyDraft = ""
        }
        if !iflytekSecretDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            iflytekSecretDraft = ""
        }
        loadIFlytek()
        iflytekMessage = saved ? "已保存，点「试听」听听效果" : "还缺 APIKey 或 APISecret"
    }

    private func clearIFlytek() {
        SettingsActions.clearIFlytek()
        iflytekAppID = ""
        iflytekKeyDraft = ""
        iflytekSecretDraft = ""
        iflytekVoice = "x4_yezi"
        loadIFlytek()
        iflytekMessage = iflytekSaved
            ? "本机覆盖已清除，仍在用构建配置"
            : "已清除"
    }
}

struct SettingsVolcanoSection: View {
    @State private var showVolcano = false
    @State private var volcanoAppID = ""
    @State private var volcanoToken = ""
    @State private var volcanoSaved = false
    @State private var volcanoTesting = false
    @State private var volcanoMessage: String?
    @State private var confirmClearVolcano = false

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $showVolcano) {
                SettingsFieldRow(
                    label: "APP ID",
                    text: $volcanoAppID,
                    secure: false,
                    placeholder: "控制台 APP ID"
                )
                SettingsFieldRow(
                    label: "Access Token",
                    text: $volcanoToken,
                    secure: true,
                    placeholder: volcanoSaved ? "已保存" : "控制台 Access Token"
                )

                HStack(spacing: Space.m) {
                    Button("保存", action: saveVolcano)
                    if volcanoSaved {
                        Button("清除", role: .destructive) {
                            confirmClearVolcano = true
                        }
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
                SettingsSectionLabel(
                    title: "火山实时语音",
                    icon: "bolt.horizontal.circle",
                    summary: VolcanoConfig.isConfigured
                        ? VolcanoConfig.sourceDescription
                        : "未配置"
                )
            }
            .onAppear { loadVolcano() }
        }
        .alert("清除火山实时语音配置？", isPresented: $confirmClearVolcano) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive, action: clearVolcano)
        } message: {
            Text("清除本机手动填写的凭证，若无内置凭证将回退到普通语音通话。")
        }
    }

    private func loadVolcano() {
        let state = SettingsActions.loadVolcano()
        volcanoAppID = state.appID
        volcanoToken = ""
        volcanoSaved = state.isSaved
    }

    private func saveVolcano() {
        guard !volcanoAppID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !volcanoToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            volcanoMessage = "APP ID 和 Access Token 都要填"
            return
        }

        let saved = SettingsActions.saveVolcano(
            appID: volcanoAppID,
            accessToken: volcanoToken
        )
        volcanoToken = ""
        loadVolcano()
        volcanoMessage = saved
            ? "已保存，语音通话会优先用火山实时语音"
            : "保存失败，可能是 Keychain 不可用；可以用构建注入"
    }

    private func clearVolcano() {
        SettingsActions.clearVolcano()
        volcanoToken = ""
        volcanoMessage = VolcanoConfig.isConfigured
            ? "已清除手动填写，当前改用 App 内置凭证"
            : "已清除，语音通话回到原来的识别 + 朗读"
        loadVolcano()
    }

    private func testVolcano() async {
        volcanoTesting = true
        defer { volcanoTesting = false }
        volcanoMessage = await SettingsActions.testVolcano(
            appID: volcanoAppID,
            accessToken: volcanoToken
        )
    }
}
