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

    func testAutomaticRefreshSkipsWithinCooldownAndRunsAfterCooldown() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: true,
                isHomeSelected: true,
                useCurrentLocation: true,
                savedPlace: hangzhou,
                force: false,
                lastRefreshAt: base,
                now: base.addingTimeInterval(60)
            ),
            .idle
        )

        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: true,
                isHomeSelected: true,
                useCurrentLocation: true,
                savedPlace: hangzhou,
                force: true,
                lastRefreshAt: base,
                now: base.addingTimeInterval(60)
            ),
            .currentLocation(fallback: hangzhou)
        )

        XCTAssertEqual(
            DashboardWeatherRefreshPolicy.action(
                isAppActive: true,
                isHomeSelected: true,
                useCurrentLocation: true,
                savedPlace: hangzhou,
                force: false,
                lastRefreshAt: base,
                now: base.addingTimeInterval(DashboardWeatherRefreshPolicy.defaultCooldown)
            ),
            .currentLocation(fallback: hangzhou)
        )
    }

    func testLocationPlaceNameFormatting() {
        XCTAssertEqual(
            LocationProvider.formatPlaceName(locality: "杭州市", subLocality: "西湖区", administrativeArea: "浙江省"),
            "杭州市 · 西湖区"
        )
        XCTAssertEqual(
            LocationProvider.formatPlaceName(locality: "上海市", subLocality: "上海市", administrativeArea: "上海市"),
            "上海市"
        )
        XCTAssertEqual(
            LocationProvider.formatPlaceName(locality: nil, subLocality: "朝阳区", administrativeArea: "北京市"),
            "北京市 · 朝阳区"
        )
        XCTAssertNil(
            LocationProvider.formatPlaceName(locality: nil, subLocality: nil, administrativeArea: nil)
        )
    }
}
