import SwiftUI
import XCTest
@testable import GameMate

@MainActor
final class SettingsStoreTests: XCTestCase {
    private func makeDefaults() throws -> UserDefaults {
        let suite = "settings-store-test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock {
            defaults.removePersistentDomain(forName: suite)
        }
        return defaults
    }

    func testDirectMutationsPersistImmediately() throws {
        let defaults = try makeDefaults()
        let settings = SettingsStore(defaults: defaults)

        settings.place = Place(name: "杭州", latitude: 30.2741, longitude: 120.1551)
        settings.useCurrentLocation = true
        settings.assistantName = "小鲸"

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.place.name, "杭州")
        XCTAssertTrue(reloaded.useCurrentLocation)
        XCTAssertEqual(reloaded.assistantName, "小鲸")
    }

    func testFirstRunUsesCurrentLocationWhenNoPlaceSaved() throws {
        let settings = SettingsStore(defaults: try makeDefaults())

        XCTAssertFalse(settings.place.isSet)
        XCTAssertTrue(settings.useCurrentLocation)
    }

    func testBindingPersistsWithoutExplicitSave() throws {
        let defaults = try makeDefaults()
        let settings = SettingsStore(defaults: defaults)

        settings.binding(\.eveningBrief).wrappedValue = false

        XCTAssertFalse(SettingsStore(defaults: defaults).eveningBrief)
    }
}
