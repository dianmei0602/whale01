import SwiftUI

struct AssistantMessageList: View {
    let messages: [ChatMessage]
    let steps: [AssistantViewModel.RunStep]
    let streamingText: String
    let toolNote: String?
    let isThinking: Bool
    let speaker: SpeechSpeaker
    let onRead: (String) -> Void
    let onSelectText: (String) -> Void
    let onSaveToDiary: (ChatMessage) -> Void
    let onSaveAsTodo: (ChatMessage) -> Void
    let onDelete: (ChatMessage) -> Void
    let onOpenSource: (URL) -> Void

    @ViewBuilder
    var body: some View {
        ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
            if index == 0
                || !Calendar.current.isDate(message.date, inSameDayAs: messages[index - 1].date) {
                dayDivider(message.date)
            }
            AssistantMessageRow(
                message: message,
                speaker: speaker,
                onRead: onRead,
                onSelectText: onSelectText,
                onSaveToDiary: onSaveToDiary,
                onSaveAsTodo: onSaveAsTodo,
                onDelete: onDelete,
                onOpenSource: onOpenSource
            )
        }

        if !steps.isEmpty {
            stepsCard
        }

        if !streamingText.isEmpty {
            streamingBubble
        }

        if let toolNote {
            toolNoteRow(toolNote)
        }

        if isThinking && streamingText.isEmpty {
            thinkingRow
        }
    }

    private func dayDivider(_ date: Date) -> some View {
        Text("\(AssistantDateText.day(date)) \(AssistantDateText.time(date))")
            .font(.system(.caption))
            .foregroundStyle(Theme.tertiaryText)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
    }

    /// 一次要做三件以上时，把步骤摊开：做一件划掉一件
    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(steps) { step in
                HStack(spacing: Space.s) {
                    Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13))
                        .foregroundStyle(step.done ? Theme.accentAlt : Theme.tertiaryText)

                    Text(step.title)
                        .font(.gmMeta)
                        .foregroundStyle(step.done ? Theme.secondaryText : Theme.textPrimary)

                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(corner: 12, padding: 0)
    }

    private var streamingBubble: some View {
        HStack(alignment: .top, spacing: 0) {
            // 流式阶段不解析链接：最终消息由 UITextView 的 dataDetectorTypes 负责，
            // 这里只做纯文本渲染，避免每 80ms 对整个增长中的文本做一次 URL 扫描。
            Text(streamingText + "▍")
                .font(.body)
                .lineSpacing(2)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Space.s + 4)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Theme.bubbleIncoming)
                )
            Spacer(minLength: 48)
        }
    }

    private func toolNoteRow(_ note: String) -> some View {
        HStack(spacing: Space.xs) {
            ProgressView()
                .controlSize(.mini)
                .tint(Theme.tertiaryText)
            Text(note)
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var thinkingRow: some View {
        HStack(spacing: Space.xs) {
            ProgressView()
                .controlSize(.mini)
                .tint(Theme.accentAlt)
            Text("正在思考…")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
        .frame(maxWidth: .infinity)
    }
}
