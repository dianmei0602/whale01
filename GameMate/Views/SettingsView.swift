import SwiftUI

/// 设置：系统 insetGrouped 卡片，默认全部收起，只露一行摘要
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var editing = false
    @State private var assistantDraft = SettingsAssistantDraft()

    var body: some View {
        NavigationStack {
            List {
                SettingsEditLockSection(editing: $editing)
                SettingsNotificationSection()
                SettingsProactiveSection()

                Group {
                    SettingsAppearanceSection()
                    SettingsAssistantSection(draft: $assistantDraft)
                    SettingsIFlytekSection()
                    SettingsVolcanoSection()
                    SettingsLocationSection()
                    SettingsDataSection()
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
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: finishEditing)
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func finishEditing() {
        // 填了 Key 直接点完成时按保存处理
        if !assistantDraft.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            assistantDraft.hasAssistantKey = SettingsActions.saveAssistantKey(assistantDraft.apiKey)
            assistantDraft.apiKey = ""
        }
        if !assistantDraft.tavilyKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let saved = SettingsActions.saveTavilyKey(assistantDraft.tavilyKey)
            assistantDraft.hasTavilyKey = saved
            if saved {
                assistantDraft.tavilyKey = ""
            }
        }
        dismiss()
    }
}

private struct SettingsEditLockSection: View {
    @Binding var editing: Bool

    var body: some View {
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
}

private struct SettingsProactiveSection: View {
    @Environment(SettingsStore.self) private var settings

    @State private var scheduled = ScheduledTaskStore.shared

    var body: some View {
        Section {
            NavigationLink {
                ProactiveCenterContent()
            } label: {
                SettingsSectionLabel(
                    title: "主动消息",
                    icon: "bell.badge",
                    summary: proactiveSummary
                )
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
}
