import XCTest
@testable import GameMate

final class VoiceSessionStateTests: XCTestCase {
    func testOnlyFailedAndEndedAreTerminal() {
        XCTAssertTrue(VoiceSessionState.ended.isTerminal)
        XCTAssertTrue(VoiceSessionState.failed(.microphoneDenied).isTerminal)
        XCTAssertFalse(VoiceSessionState.listening.isTerminal)
        XCTAssertFalse(VoiceSessionState.reconnecting.isTerminal)
    }

    func testUserFacingFailureUsesActionableMessage() {
        XCTAssertEqual(
            VoiceFailure.microphoneDenied.message,
            "没有麦克风权限，请到系统设置里开启"
        )
    }
}
