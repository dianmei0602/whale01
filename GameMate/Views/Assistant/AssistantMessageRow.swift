import SwiftUI
import UIKit

enum AssistantDateText {
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    static func time(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    static func day(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        return dayFormatter.string(from: date)
    }
}

struct AssistantMessageRow: View {
    let message: ChatMessage
    let speaker: SpeechSpeaker
    let onRead: (String) -> Void
    let onSelectText: (String) -> Void
    let onSaveToDiary: (ChatMessage) -> Void
    let onSaveAsTodo: (ChatMessage) -> Void
    let onDelete: (ChatMessage) -> Void
    let onOpenSource: (URL) -> Void

    /// 小屏也留出气泡与右侧空白，别让长消息顶出屏幕
    private var bubbleMaxWidth: CGFloat {
        min(320, UIScreen.main.bounds.width - 88)
    }

    var body: some View {
        let isUser = message.role == .user

        return VStack(alignment: isUser ? .trailing : .leading, spacing: Space.s) {
            if let trace = message.trace {
                traceRow(trace)
            }

            bubble
                .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)

            if !isUser, !message.text.isEmpty {
                Button {
                    onRead(message.text)
                } label: {
                    Label(readLabel, systemImage: readIcon)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 12)
            }

            if !message.cards.isEmpty {
                VStack(spacing: Space.s) {
                    ForEach(Array(message.cards.enumerated()), id: \.offset) { _, card in
                        cardView(card)
                    }
                }
                .frame(maxWidth: 320, alignment: isUser ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            }

            if !message.places.isEmpty {
                PlaceCardView(places: message.places)
            }

            if !message.sources.isEmpty {
                sourceChips(message.sources)
            }

            HStack(spacing: Space.s) {
                Text(AssistantDateText.time(message.date))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)

                if !isUser {
                    messageMenu
                }
            }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        }
    }

    /// 回答上方那行痕迹：让用户看见它做过什么
    private func traceRow(_ text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(Theme.accentAlt)
                .frame(width: 5, height: 5)

            Text(text)
                .font(.system(.caption))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 聊天里不放头像：气泡直接贴边，一行能多放两三个字
    private var bubble: some View {
        HStack(alignment: .top, spacing: 0) {
            if message.role == .assistant {
                bubbleBody
                Spacer(minLength: 48)
            } else {
                Spacer(minLength: 48)
                bubbleBody
            }
        }
    }

    private var bubbleBody: some View {
        let isUser = message.role == .user

        return VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            SelectableMessageText(
                text: message.text,
                textColor: isUser ? UIColor(Theme.onAccent) : UIColor(Theme.textPrimary),
                maxWidth: bubbleMaxWidth
            )
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, Space.s + 4)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        isUser
                            ? AnyShapeStyle(Theme.bubbleOutgoing)
                            : AnyShapeStyle(Theme.bubbleIncoming)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isUser ? Color.clear : Theme.stroke, lineWidth: 1)
            )
            .shadow(
                color: isUser ? Theme.cardShadow : Theme.cardShadow,
                radius: 6, x: 0, y: 2
            )
        }
    }

    private var messageMenu: some View {
        Menu {
            ShareLink(item: message.text) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            Button {
                onSelectText(message.text)
            } label: {
                Label("选择文本", systemImage: "text.cursor")
            }
            Button(action: copyText) {
                Label("复制全文", systemImage: "doc.on.doc")
            }
            Button {
                onRead(message.text)
            } label: {
                Label(readLabel, systemImage: readIcon)
            }
            Divider()
            Button {
                onSaveToDiary(message)
            } label: {
                Label("记到日记", systemImage: "book.closed")
            }
            Button {
                onSaveAsTodo(message)
            } label: {
                Label("存为待办", systemImage: "checklist")
            }
            Divider()
            Button(role: .destructive) {
                onDelete(message)
            } label: {
                Label("删除", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("回答操作")
    }

    /// 来源折叠成一个入口：点开才看到具体网页，避免一排链接占地方、误触
    private func sourceChips(_ sources: [ChatSource]) -> some View {
        Menu {
            ForEach(sources) { source in
                Button {
                    onOpenSource(source.url)
                } label: {
                    Text(source.title.isEmpty ? chipTitle(source) : source.title)
                        .lineLimit(1)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "link")
                    .font(.system(size: 9, weight: .semibold))
                Text(sources.count == 1 ? "引用 1 个来源" : "引用 \(sources.count) 个来源")
                    .font(.system(.caption2).weight(.medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.clear.glassPill())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("引用来源")
    }

    @ViewBuilder
    private func cardView(_ card: ChatCard) -> some View {
        switch card {
        case .stock(let stock):
            StockCardView(card: stock)
        case .todo(let todo):
            TodoCardView(card: todo)
        case .diary(let diary):
            DiaryCardView(card: diary)
        case .weather(let weather):
            WeatherCardView(card: weather)
        }
    }

    private var readLabel: String {
        guard speaker.currentText == message.text else { return "朗读" }
        if speaker.isPreparing { return "准备中" }
        if speaker.isPaused { return "继续" }
        if speaker.isSpeaking { return "暂停" }
        return "朗读"
    }

    private var readIcon: String {
        guard speaker.currentText == message.text else { return "waveform" }
        if speaker.isPreparing { return "hourglass" }
        if speaker.isPaused { return "play.fill" }
        if speaker.isSpeaking { return "pause.fill" }
        return "waveform"
    }

    private func copyText() {
        UIPasteboard.general.string = message.text
    }

    private func chipTitle(_ source: ChatSource) -> String {
        let title = source.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty, title.count <= 12 { return title }

        let host = (source.url.host ?? "").replacingOccurrences(of: "www.", with: "")
        return host.isEmpty ? "来源" : host
    }
}
