import XCTest
@testable import GameMate

final class DiscoverRefreshPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testRefreshRequiresActiveAppAndSelectedDiscoverTab() {
        XCTAssertFalse(
            DiscoverRefreshPolicy.shouldRefresh(
                isAppActive: false,
                isDiscoverSelected: true,
                lastAutomaticRefreshAt: nil,
                now: now
            )
        )
        XCTAssertFalse(
            DiscoverRefreshPolicy.shouldRefresh(
                isAppActive: true,
                isDiscoverSelected: false,
                lastAutomaticRefreshAt: nil,
                now: now
            )
        )
    }

    func testVisibleDiscoverRefreshesWithoutPreviousAutomaticRefresh() {
        XCTAssertTrue(
            DiscoverRefreshPolicy.shouldRefresh(
                isAppActive: true,
                isDiscoverSelected: true,
                lastAutomaticRefreshAt: nil,
                now: now
            )
        )
    }

    func testVisibleDiscoverWaitsForCooldown() {
        let lastRefresh = now.addingTimeInterval(-10)

        XCTAssertFalse(
            DiscoverRefreshPolicy.shouldRefresh(
                isAppActive: true,
                isDiscoverSelected: true,
                lastAutomaticRefreshAt: lastRefresh,
                now: now
            )
        )
        XCTAssertTrue(
            DiscoverRefreshPolicy.shouldRefresh(
                isAppActive: true,
                isDiscoverSelected: true,
                lastAutomaticRefreshAt: lastRefresh.addingTimeInterval(-10),
                now: now
            )
        )
    }
}

final class RefreshQueueStateTests: XCTestCase {
    func testIdleStateAllowsImmediateLoad() {
        var queue = RefreshQueueState()

        XCTAssertTrue(queue.request(force: true, isLoading: false))
        XCTAssertFalse(queue.pendingForceRefresh)
    }

    func testForcedRequestQueuesOnceWhileLoading() {
        var queue = RefreshQueueState()

        XCTAssertFalse(queue.request(force: true, isLoading: true))
        XCTAssertFalse(queue.request(force: true, isLoading: true))
        XCTAssertTrue(queue.pendingForceRefresh)
        XCTAssertTrue(queue.finish())
        XCTAssertFalse(queue.pendingForceRefresh)
        XCTAssertFalse(queue.finish())
    }

    func testNonForcedRequestDoesNotQueueWhileLoading() {
        var queue = RefreshQueueState()

        XCTAssertFalse(queue.request(force: false, isLoading: true))
        XCTAssertFalse(queue.finish())
    }
}

final class HTTPRequestCacheTests: XCTestCase {
    private let url = URL(string: "https://example.com/feed")!

    func testDefaultRequestUsesProtocolCachePolicy() {
        let request = HTTP.makeGetRequest(url)

        XCTAssertEqual(request.cachePolicy, .useProtocolCachePolicy)
    }

    func testNetworkOnlyRequestIgnoresLocalCache() {
        let request = HTTP.makeGetRequest(url, cacheBehavior: .networkOnly)

        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalCacheData)
    }
}
