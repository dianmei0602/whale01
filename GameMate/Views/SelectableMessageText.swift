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
        view.textAlignment = .left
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
            view.attributedText = attributed(coordinator: context.coordinator)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let available = min(proposal.width ?? maxWidth, maxWidth)
        guard available > 0 else { return nil }

        let attr = attributed(coordinator: context.coordinator)

        // 单行能放下就用文字的自然宽度，别把短消息撑成整行
        let singleLine: CGSize
        if let cached = context.coordinator.cachedSingleLine {
            singleLine = cached
        } else {
            let size = attr.size()
            context.coordinator.cachedSingleLine = size
            singleLine = size
        }
        if ceil(singleLine.width) <= available {
            return CGSize(width: ceil(singleLine.width) + 1, height: ceil(singleLine.height) + 1)
        }

        if let hit = context.coordinator.cachedWrapped[available] {
            return hit
        }

        let bounds = attr.boundingRect(
            with: CGSize(width: available, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        let result = CGSize(width: available, height: ceil(bounds.height) + 1)
        if context.coordinator.cachedWrapped.count > 8 {
            context.coordinator.cachedWrapped.removeAll()
        }
        context.coordinator.cachedWrapped[available] = result
        return result
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(openURL: openURL)
    }

    private func attributed(coordinator: Coordinator) -> NSAttributedString {
        let font = UIFont.preferredFont(forTextStyle: .body)
        if coordinator.cachedText == text,
           coordinator.cachedColor == textColor,
           coordinator.cachedFontSize == font.pointSize,
           let cached = coordinator.cachedAttributed {
            return cached
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        let result = NSAttributedString(
            string: text,
            attributes: [
                .font: font,
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
        )
        coordinator.cachedText = text
        coordinator.cachedColor = textColor
        coordinator.cachedFontSize = font.pointSize
        coordinator.cachedAttributed = result
        coordinator.cachedSingleLine = nil
        coordinator.cachedWrapped.removeAll()
        return result
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var openURL: OpenURLAction
        var color: UIColor?
        var cachedText: String?
        var cachedColor: UIColor?
        var cachedFontSize: CGFloat?
        var cachedAttributed: NSAttributedString?
        var cachedSingleLine: CGSize?
        var cachedWrapped: [CGFloat: CGSize] = [:]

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
