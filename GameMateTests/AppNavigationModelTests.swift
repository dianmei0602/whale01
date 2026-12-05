import XCTest
@testable import GameMate

@MainActor
final class AppNavigationModelTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName = ""

    override func setUp() {
        super.setUp()
        suiteName = "AppNavigationModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testRepeatedCallIntentKeepsOnePendingCall() {
        let model = AppNavigationModel(initialTab: .home, defaults: defaults)
        model.send(.present(.call(origin: .home)))
        model.send(.present(.call(origin: .home)))
        XCTAssertEqual(model.route, .call(origin: .home))
    }

    func testStockRouteCanOnlyBeConsumedOnce() {
        let model = AppNavigationModel(initialTab: .home, defaults: defaults)
        model.send(.present(.stock(code: "600519")))
        XCTAssertEqual(model.consume("stock:600519"), .stock(code: "600519"))
        XCTAssertNil(model.consume("stock:600519"))
    }

    func testTabReselectionDoesNotChangeSelection() {
        let model = AppNavigationModel(initialTab: .notes, defaults: defaults)
        model.send(.reselectTab)
        XCTAssertEqual(model.selectedTab, .notes)
        XCTAssertEqual(model.reselectCount, 1)
    }

    func testCallDismissRestoresOriginTab() {
        let model = AppNavigationModel(initialTab: .assistant, defaults: defaults)
        model.send(.present(.call(origin: .assistant)))
        model.dismissCurrentRoute()
        XCTAssertEqual(model.selectedTab, .assistant)
        XCTAssertNil(model.route)
    }

    func testStartTabArgumentWinsOverSavedTab() {
        defaults.set(AppTab.notes.rawValue, forKey: "app.lastTab")
        let model = AppNavigationModel(
            defaults: defaults,
            arguments: ["GameMate", "-startTab", "discover"]
        )
        XCTAssertEqual(model.selectedTab, .discover)
    }
}
