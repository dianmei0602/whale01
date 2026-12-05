import Foundation
import Observation

@MainActor
@Observable
final class AppNavigationModel {
    static let shared = AppNavigationModel()

    private(set) var selectedTab: AppTab
    private(set) var route: AppRoute?
    private(set) var reselectCount = 0

    private let defaults: UserDefaults
    private static let lastTabKey = "app.lastTab"

    init(
        initialTab: AppTab? = nil,
        defaults: UserDefaults = .standard,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) {
        self.defaults = defaults
        if let initialTab {
            selectedTab = initialTab
        } else if let index = arguments.firstIndex(of: "-startTab"),
                  arguments.index(after: index) < arguments.endIndex,
                  let tab = AppTab(rawValue: arguments[arguments.index(after: index)]) {
            selectedTab = tab
        } else if let raw = defaults.string(forKey: Self.lastTabKey),
                  let saved = AppTab(rawValue: raw) {
            selectedTab = saved
        } else {
            selectedTab = .home
        }
    }

    func send(_ intent: AppNavigationIntent) {
        switch intent {
        case .selectTab(let tab):
            selectedTab = tab
            rememberTab()
        case .reselectTab:
            reselectCount += 1
        case .present(let route):
            if self.route?.id != route.id {
                self.route = route
            }
        }
    }

    func requestCall(from origin: AppTab? = nil) {
        send(.present(.call(origin: origin ?? selectedTab)))
    }

    func consume(_ routeID: String) -> AppRoute? {
        guard route?.id == routeID else { return nil }
        let consumed = route
        dismissCurrentRoute()
        return consumed
    }

    func dismissCurrentRoute() {
        if case .call(let origin) = route {
            selectedTab = origin
            rememberTab()
        }
        route = nil
    }

    func rememberTab() {
        defaults.set(selectedTab.rawValue, forKey: Self.lastTabKey)
    }
}
