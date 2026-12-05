import AVFoundation
import XCTest
@testable import GameMate

@MainActor
final class AudioSessionCoordinatorTests: XCTestCase {
    func testVoiceActivationUsesPlayAndRecordOnlyOnce() throws {
        let state = DriverState()
        let coordinator = AudioSessionCoordinator(driver: state.driver)

        try coordinator.activateVoice()
        try coordinator.activateVoice()

        XCTAssertEqual(state.categoryRequests, 1)
        XCTAssertEqual(state.activeRequests, [true])
    }

    func testDeactivateForVoiceDoesNotRunWhenInactive() {
        let state = DriverState()
        let coordinator = AudioSessionCoordinator(driver: state.driver)

        coordinator.deactivateVoice()

        XCTAssertEqual(state.activeRequests, [])
    }

    func testVoiceKeepsPlaybackCategoryFromOverriding() throws {
        let state = DriverState()
        let coordinator = AudioSessionCoordinator(driver: state.driver)

        try coordinator.activateVoice()
        coordinator.activatePlayback()

        XCTAssertEqual(state.categoryRequests, 1)
        XCTAssertEqual(state.lastCategory, .playAndRecord)
    }

    func testLastVoiceUserDeactivatesTheSession() throws {
        let state = DriverState()
        let coordinator = AudioSessionCoordinator(driver: state.driver)

        try coordinator.activateVoice()
        try coordinator.activateVoice()
        coordinator.deactivateVoice()
        coordinator.deactivateVoice()

        XCTAssertEqual(state.activeRequests, [true, false])
    }
}

@MainActor
private final class DriverState {
    var categoryRequests = 0
    var activeRequests: [Bool] = []
    var lastCategory: AVAudioSession.Category?

    var driver: AudioSessionDriver {
        AudioSessionDriver(
            setCategory: { [weak self] category, _, _ in
                self?.lastCategory = category
                self?.categoryRequests += 1
            },
            setActive: { [weak self] active, _ in
                self?.activeRequests.append(active)
            },
            overrideSpeaker: {},
            outputUsesBuiltInReceiver: { false }
        )
    }
}
