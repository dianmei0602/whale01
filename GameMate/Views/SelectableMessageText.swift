import SwiftUI
import UIKit

/// 聊天气泡里的文字用 UITextView 承载：长按就能像系统文本一样自由拖选、复制。
/// SwiftUI 的 `Text.textSelection` 在 ScrollView / 手势环境里经常选不动，这里直接用原生控件。
struct SelectableMessageText: UIViewRepresentable {
    let text: String
    let textColor: UIColor
    var maxWidth: CGFloat = 320

    @Environment(\.openURL) private var openURL

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.textContainer.widthTracksTextView = true
        view.adjustsFontForContentSizeCategory = true
        view.delegate = context.coordinator
        view.dataDetectorTypes = [.link]
        view.linkTextAttributes = [
            .foregroundColor: UIColor(Theme.accent),
            .underlineStyle: 0
        ]
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.openURL = openURL
        // 内容没变就别重设，避免用户正在拖选时被刷新打断
        if view.text != text || context.coordinator.color != textColor {
            context.coordinator.color = textColor
            view.attributedText = attributed
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let available = min(proposal.width ?? maxWidth, maxWidth)
        guard available > 0 else { return nil }

        let bounds = attributed.boundingRect(
            with: CGSize(width: available, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        let width = min(available, ceil(bounds.width) + 1)
        let height = attributed.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        ).height
        return CGSize(width: width, height: ceil(height) + 1)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(openURL: openURL)
    }

    private var attributed: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        return NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.preferredFont(forTextStyle: .body),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
        )
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var openURL: OpenURLAction
        var color: UIColor?

        init(openURL: OpenURLAction) {
            self.openURL = openURL
        }

        func textView(
            _ textView: UITextView,
            shouldInteractWith URL: URL,
            in characterRange: NSRange,
            interaction: UITextItemInteraction
        ) -> Bool {
            openURL(URL)
            return false
        }
    }
}
