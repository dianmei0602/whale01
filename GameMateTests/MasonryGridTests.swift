import XCTest
@testable import GameMate

final class MasonryGridTests: XCTestCase {
    func testBalancerDistributesHeavierItemsAcrossColumns() {
        let items = [100, 30, 30, 30, 40]
        let split = MasonryBalancer.split(items) { $0 }

        let leftSum = split.left.map(\.item).reduce(0, +)
        let rightSum = split.right.map(\.item).reduce(0, +)

        XCTAssertEqual(split.left.map(\.item), [100])
        XCTAssertEqual(split.right.map(\.item), [30, 30, 30, 40])
        XCTAssertLessThanOrEqual(abs(leftSum - rightSum), 40)
    }

    func testBalancerPreservesOriginalIndices() {
        let items = ["a", "bb", "ccc", "dddd"]
        let split = MasonryBalancer.split(items) { $0.count }
        let allIndices = (split.left.map(\.index) + split.right.map(\.index)).sorted()
        XCTAssertEqual(allIndices, [0, 1, 2, 3])
    }
}
