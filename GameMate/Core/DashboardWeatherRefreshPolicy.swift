import Foundation

enum DashboardWeatherRefreshAction: Equatable {
    case idle
    case currentLocation(fallback: Place?)
    case savedPlace(Place)
}

enum DashboardWeatherRefreshPolicy {
    static func action(
        isAppActive: Bool,
        isHomeSelected: Bool,
        useCurrentLocation: Bool,
        savedPlace: Place
    ) -> DashboardWeatherRefreshAction {
        guard isAppActive, isHomeSelected else { return .idle }

        if useCurrentLocation {
            return .currentLocation(fallback: savedPlace.isSet ? savedPlace : nil)
        }
        return .savedPlace(savedPlace)
    }
}
