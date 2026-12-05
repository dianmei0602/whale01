import Foundation

/// 资讯卡「翻译 / 原文」按钮的纯状态机。
///
/// 卡片本体是打开原文的 Button，翻译是叠在上面的独立 Button；两者不能互相
/// 触发。把状态判断抽出来，既避免 UI 里嵌套 Button，也能用 XCTest 静态验证。
enum NewsCardTranslateAction: Equatable {
    case showOriginal
    case showTranslation
    case translate
    case retry
    case unavailable
}

enum NewsCardSemantics {
    static func translateAction(
        showingTranslation: Bool,
        hasTranslation: Bool,
        isTranslating: Bool,
        didFail: Bool
    ) -> NewsCardTranslateAction {
        if isTranslating { return .unavailable }
        if didFail { return .retry }
        if showingTranslation { return .showOriginal }
        if hasTranslation { return .showTranslation }
        return .translate
    }

    /// 翻译成功但内容为空时仍然显示原文，避免卡片变成空白
    static func displayedTitle(
        original: String,
        translation: String?,
        showingTranslation: Bool
    ) -> String {
        guard showingTranslation,
              let translation,
              !translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return original
        }
        return translation
    }
}
