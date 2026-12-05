import XCTest
@testable import GameMate

final class DashboardWeatherRefreshPolicyTests: XCTestCase {
    private let hangzhou = Place(name: "杭州", latitude: 30.2741, longitude: 120.1551)

    func testDoesNothingWhileAppIsNotVisible() {
        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: false,
                isHomeSelected: true,
                useCurrentLocation: true,
                savedPlace: hangzhou
            ),
            .idle
        )
    }

    func testCurrentLocationUsesSavedPlaceAsFallback() {
        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: true,
                isHomeSelected: true,
                useCurrentLocation: true,
                savedPlace: hangzhou
            ),
            .currentLocation(fallback: hangzhou)
        )
    }

    func testManualModeReloadsSavedPlace() {
        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: true,
                isHomeSelected: true,
                useCurrentLocation: false,
                savedPlace: hangzhou
            ),
            .savedPlace(hangzhou)
        )
    }
}
