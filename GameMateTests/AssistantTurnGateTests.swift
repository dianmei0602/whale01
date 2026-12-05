import XCTest
@testable import GameMate

@MainActor
final class AssistantTurnGateTests: XCTestCase {
    func testWaitersAcquireInFIFOOrder() async {
        let gate = AssistantTurnGate(maxWaiting: 2)
        let acquiredByTest = await gate.acquire()
        XCTAssertTrue(acquiredByTest)

        var order: [Int] = []
        let first = Task { @MainActor in
            let acquired = await gate.acquire()
            order.append(1)
            gate.release()
            return acquired
        }
        await waitUntil { gate.waitingCount == 1 }

        let second = Task { @MainActor in
            let acquired = await gate.acquire()
            order.append(2)
            gate.release()
            return acquired
        }
        await waitUntil { gate.waitingCount == 2 }

        gate.release()
        let firstAcquired = await first.value
        let secondAcquired = await second.value

        XCTAssertTrue(firstAcquired)
        XCTAssertTrue(secondAcquired)
        XCTAssertEqual(order, [1, 2])
    }

    func testQueueRejectsWorkBeyondConfiguredLimit() async {
        let gate = AssistantTurnGate(maxWaiting: 2)
        let acquiredByTest = await gate.acquire()
        XCTAssertTrue(acquiredByTest)

        let first = Task { @MainActor in await gate.acquire() }
        let second = Task { @MainActor in await gate.acquire() }
        await waitUntil { gate.waitingCount == 2 }

        let rejected = await gate.acquire()
        XCTAssertFalse(rejected)

        gate.release()
        let firstAcquired = await first.value
        XCTAssertTrue(firstAcquired)
        gate.release()
        let secondAcquired = await second.value
        XCTAssertTrue(secondAcquired)
        gate.release()
    }

    private func waitUntil(_ condition: @escaping @MainActor () -> Bool) async {
        for _ in 0..<200 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("等待条件超时")
    }
}
