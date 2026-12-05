import XCTest
@testable import GameMate

@MainActor
final class TurnOutputTests: XCTestCase {
    func testIndependentOutputsDoNotLeakIntoEachOther() throws {
        let first = TurnOutput()
        let second = TurnOutput()

        first.addPlace(makePlace(name: "第一处"))
        first.addSource(
            title: "第一篇",
            url: try XCTUnwrap(URL(string: "https://example.com/one"))
        )

        XCTAssertEqual(first.places.map(\.name), ["第一处"])
        XCTAssertEqual(first.sources.map(\.title), ["第一篇"])
        XCTAssertTrue(second.places.isEmpty)
        XCTAssertTrue(second.sources.isEmpty)
    }

    func testCardsKeepInsertionOrderAndStopAtLimit() {
        let output = TurnOutput(cardLimit: 3)

        for city in ["上海", "杭州", "北京", "成都"] {
            output.addCard(.weather(WeatherCard(
                city: city,
                temperature: 20,
                condition: "晴",
                high: 24,
                low: 16
            )))
        }

        XCTAssertEqual(output.cards.count, 3)
        XCTAssertEqual(output.cards.compactMap(\.weatherCity), ["上海", "杭州", "北京"])
    }

    func testPlacesAndSourcesDeduplicateByStableIdentity() throws {
        let output = TurnOutput()
        let place = makePlace(name: "同一处")
        let url = try XCTUnwrap(URL(string: "https://example.com/same"))

        output.addPlace(place)
        output.addPlace(place)
        output.addSource(title: "第一次", url: url)
        output.addSource(title: "第二次", url: url)

        XCTAssertEqual(output.places.count, 1)
        XCTAssertEqual(output.sources.count, 1)
        XCTAssertEqual(output.sources.first?.title, "第一次")
    }

    private func makePlace(name: String) -> ChatPlace {
        ChatPlace(
            id: "\(name)|31.2|121.4",
            name: name,
            address: nil,
            latitude: 31.2,
            longitude: 121.4,
            distanceMeters: 10
        )
    }
}

private extension ChatCard {
    var weatherCity: String? {
        guard case .weather(let weather) = self else { return nil }
        return weather.city
    }
}
