import SwiftUI

/// 把回答里的网址识别出来，变成可点的链接
enum LinkText {
    static func attributed(_ text: String) -> AttributedString {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return AttributedString(text)
        }

        let source = text as NSString
        var output = AttributedString()
        var cursor = 0

        for match in detector.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            if match.range.location > cursor {
                output += AttributedString(
                    source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                )
            }

            var piece = AttributedString(source.substring(with: match.range))
            if let url = match.url {
                piece.link = url
                piece.foregroundColor = Theme.accent
            }
            output += piece

            cursor = match.range.location + match.range.length
        }

        if cursor < source.length {
            output += AttributedString(source.substring(from: cursor))
        }
        return output
    }
}