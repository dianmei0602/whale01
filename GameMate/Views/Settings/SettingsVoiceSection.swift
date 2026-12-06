import SwiftUI

struct SettingsVolcanoSection: View {
    @State private var showVolcano = false
    @State private var volcanoAppID = ""
    @State private var volcanoToken = ""
    @State private var volcanoSaved = false
    @State private var volcanoTesting = false
    @State private var volcanoMessage: String?
    @State private var confirmClearVolcano = false
    @State private var speech = SpeechSpeaker()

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

                if VolcanoConfig.isConfigured {
                    Button {
                        speech.speak("你好，我是鲸鱼。现在所有朗读都使用火山语音。")
                    } label: {
                        Label("试听朗读", systemImage: "speaker.wave.2.fill")
                    }
                }

                if let volcanoMessage {
                    Text(volcanoMessage)
                        .font(.caption)
                        .foregroundStyle(Theme.accentAlt)
                }

                Text("语音输入、实时语音和全局朗读统一走火山；朗读使用与实时对话相同的音色。")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            } label: {
                SettingsSectionLabel(
                    title: "火山语音",
                    icon: "bolt.horizontal.circle",
                    summary: VolcanoConfig.isConfigured
                        ? VolcanoConfig.sourceDescription
                        : "未配置"
                )
            }
            .onAppear { loadVolcano() }
        }
        .alert("清除火山语音配置？", isPresented: $confirmClearVolcano) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive, action: clearVolcano)
        } message: {
            Text("清除手动填写的凭证后，将改用 App 内置配置。")
        }
        .onDisappear {
            speech.stop()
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
            ? "已保存，语音输入、对话和朗读都会使用火山"
            : "保存失败，可能是 Keychain 不可用；可以用构建注入"
    }

    private func clearVolcano() {
        SettingsActions.clearVolcano()
        volcanoToken = ""
        volcanoMessage = VolcanoConfig.isConfigured
            ? "已清除手动填写，当前改用 App 内置凭证"
            : "已清除，请重新配置火山语音"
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
