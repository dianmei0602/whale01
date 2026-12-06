import Foundation

enum DashboardWeatherRefreshAction: Equatable {
    case idle
    case currentLocation(fallback: Place?)
    case savedPlace(Place)
}

enum DashboardWeatherRefreshPolicy {
    /// 天气不需要每次冷启动都重新定位，保留 15 分钟缓存窗口。
    static let defaultCooldown: TimeInterval = 15 * 60

    static func action(
        isAppActive: Bool,
        isHomeSelected: Bool,
        useCurrentLocation: Bool,
        savedPlace: Place,
        force: Bool = true,
        lastRefreshAt: Date? = nil,
        now: Date = Date(),
        cooldown: TimeInterval = defaultCooldown
    ) -> DashboardWeatherRefreshAction {
        guard isAppActive, isHomeSelected else { return .idle }

        if !force,
           let lastRefreshAt,
           now.timeIntervalSince(lastRefreshAt) < cooldown {
            return .idle
        }

        if useCurrentLocation {
            return .currentLocation(fallback: savedPlace.isSet ? savedPlace : nil)
        }
        return .savedPlace(savedPlace)
    }
}
