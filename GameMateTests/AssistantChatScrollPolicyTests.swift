import XCTest
@testable import GameMate

final class AssistantChatScrollPolicyTests: XCTestCase {
    func testEnteringChatPinsLatestEvenWhenPreviousPositionWasHigher() {
        XCTAssertTrue(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .surfaceBecameVisible,
                isNearBottom: false
            )
        )
        XCTAssertTrue(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .conversationChanged,
                isNearBottom: false
            )
        )
        XCTAssertTrue(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .userMessageAdded,
                isNearBottom: false
            )
        )
    }

    func testAssistantContentOnlyFollowsWhenAlreadyNearBottom() {
        XCTAssertFalse(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .assistantMessageAdded,
                isNearBottom: false
            )
        )
        XCTAssertTrue(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .assistantMessageAdded,
                isNearBottom: true
            )
        )
        XCTAssertFalse(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .contentChanged,
                isNearBottom: false
            )
        )
        XCTAssertTrue(
            AssistantChatScrollPolicy.shouldPinToLatest(
                for: .contentChanged,
                isNearBottom: true
            )
        )
    }
}
