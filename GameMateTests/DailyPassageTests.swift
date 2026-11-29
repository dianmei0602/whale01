import XCTest
@testable import GameMate

final class DailyPassageTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }

    private func time(day: Int, hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
    }

    func testLibraryIsBundled() {
        XCTAssertEqual(DailyPassages.all.count, 730)
        XCTAssertTrue(DailyPassages.all.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty })
        XCTAssertEqual(Set(DailyPassages.all.map(\.id)).count, DailyPassages.all.count)
    }

    func testTwoSlotsPerDayUseDifferentPassages() {
        let morning = DailyPassages.index(now: time(day: 5, hour: 9), calendar: calendar)
        let evening = DailyPassages.index(now: time(day: 5, hour: 15), calendar: calendar)
        XCTAssertNotEqual(morning, evening)
    }

    func testNextChangeIsNoonThenMidnight() {
        let noon = DailyPassages.nextChange(now: time(day: 5, hour: 9), calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: noon), 12)
        XCTAssertTrue(calendar.isDate(noon, inSameDayAs: time(day: 5, hour: 9)))

        let midnight = DailyPassages.nextChange(now: time(day: 5, hour: 15), calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: midnight), 0)
        XCTAssertTrue(calendar.isDate(midnight, inSameDayAs: time(day: 6, hour: 0)))
    }
}
