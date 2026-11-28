import SwiftUI

/// 对话记录：切换、删除、新建
struct ConversationListView: View {
    @Environment(\.dismiss) private var dismiss

    let model: AssistantViewModel

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        model.startNewConversation()
                        dismiss()
                    } label: {
                        Label("新对话", systemImage: "square.and.pencil")
                            .font(.gmBody.weight(.medium))
                    }
                    .disabled(model.isThinking)
                } footer: {
                    if model.isThinking {
                        Text("回答还没结束，等它说完再切换。")
                    }
                }

                Section {
                    ForEach(model.conversations.metas) { meta in
                        Button {
                            model.switchTo(meta.id)
                            dismiss()
                        } label: {
                            row(meta)
                        }
                        .buttonStyle(.plain)
                        .disabled(model.isThinking)
                        .listRowBackground(
                            meta.id == model.activeConversationID
                                ? Theme.accent.opacity(0.10)
                                : Color.clear
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button("删除", role: .destructive) {
                                model.deleteConversation(meta.id)
                            }
                        }
                    }
                } header: {
                    Text("最近的对话")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("对话记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func row(_ meta: ConversationMeta) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 3) {
                Text(meta.title)
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                if !meta.preview.isEmpty {
                    Text(meta.preview)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: Space.s)

            Text(Format.relative(meta.updatedAt))
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .contentShape(Rectangle())
    }
}
