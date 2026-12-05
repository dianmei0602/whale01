import SwiftUI

struct AssistantChatHeader: View {
    let title: String
    let statusLine: String
    let isMutedToday: Bool
    let hasMessages: Bool
    let exportText: String
    let onStartCall: () -> Void
    let onOpenSettings: () -> Void
    let onOpenHistory: () -> Void
    let onNewConversation: () -> Void
    let onToggleProactiveMute: () -> Void
    let onOpenBackground: () -> Void
    let onRequestClear: () -> Void

    var body: some View {
        PageHeader(title: title, subtitle: statusLine) {
            HStack(spacing: Space.s) {
                // 图标电话太容易被当成装饰：这里直接写出「实时对话」，始终可见
                HeaderLabelButton(title: "实时对话", systemName: "phone.fill") {
                    onStartCall()
                }
                .accessibilityLabel("和鲸鱼实时对话")

                Menu {
                    Button(action: onOpenSettings) {
                        Label("设置", systemImage: "gearshape")
                    }
                    Divider()
                    Button(action: onOpenHistory) {
                        Label("对话历史", systemImage: "clock.arrow.circlepath")
                    }
                    Button(action: onNewConversation) {
                        Label("新对话", systemImage: "square.and.pencil")
                    }
                    if isMutedToday {
                        Button(action: onToggleProactiveMute) {
                            Label("恢复今天的提醒", systemImage: "bell")
                        }
                    } else {
                        Button(action: onToggleProactiveMute) {
                            Label("今天别打扰", systemImage: "moon.zzz")
                        }
                    }
                    Divider()
                    ShareLink(item: exportText) {
                        Label("导出对话", systemImage: "square.and.arrow.down")
                    }
                    .disabled(!hasMessages)
                    Button(action: onOpenBackground) {
                        Label("更换聊天背景", systemImage: "photo.on.rectangle")
                    }
                    Button("清空对话", role: .destructive, action: onRequestClear)
                        .disabled(!hasMessages)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 46, height: 46)
                        .softControl(in: Circle())
                        .contentShape(Circle())
                }
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, ignoresSafeAreaEdges: .top)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.stroke.opacity(0.5))
                .frame(height: 0.5)
        }
    }
}
