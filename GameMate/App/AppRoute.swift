import Foundation

enum AppTab: String, Hashable, CaseIterable {
    case home
    case assistant
    case discover
    case notes
}

enum AppRoute: Equatable, Identifiable {
    case stock(code: String?)
    case proactive
    case settings
    case call(origin: AppTab)

    var id: String {
        switch self {
        case .stock(let code):
            return "stock:\(code ?? "")"
        case .proactive:
            return "proactive"
        case .settings:
            return "settings"
        case .call(let origin):
            return "call:\(origin.rawValue)"
        }
    }

    var isSheet: Bool {
        if case .call = self { return false }
        return true
    }

    var isFullScreen: Bool {
        if case .call = self { return true }
        return false
    }
}

enum AppNavigationIntent: Equatable {
    case selectTab(AppTab)
    case reselectTab
    case present(AppRoute)
}
