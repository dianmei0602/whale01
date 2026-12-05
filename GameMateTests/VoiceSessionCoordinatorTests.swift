import XCTest
import AVFoundation
@testable import GameMate

@MainActor
final class VoiceSessionCoordinatorTests: XCTestCase {
    func testEventsUpdateStateWithoutViewKnowledge() async {
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator(audio: makeAudioCoordinator())
        await coordinator.start(using: transport)

        transport.emit(.state(.connecting))
        transport.emit(.state(.listening))
        transport.emit(.transcript("帮我记一条待办"))
        await waitUntil { coordinator.transcript == "帮我记一条待办" }

        XCTAssertEqual(coordinator.state, .listening)
        XCTAssertEqual(coordinator.transcript, "帮我记一条待办")
    }

    func testHangUpStopsTransportExactlyOnce() async {
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator(audio: makeAudioCoordinator())
        await coordinator.start(using: transport)
        await coordinator.hangUp()
        await coordinator.hangUp()
        XCTAssertEqual(transport.stopCount, 1)
        XCTAssertEqual(coordinator.state, .ended)
    }

    func testMuteIsForwardedBeforeViewReadsTransport() async {
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator(audio: makeAudioCoordinator())
        await coordinator.start(using: transport)
        coordinator.toggleMute()
        XCTAssertTrue(coordinator.isMuted)
        XCTAssertEqual(transport.mutedValues, [true])
    }

    func testTerminalFailureReleasesVoiceAudio() async {
        let state = AudioDriverState()
        let audio = AudioSessionCoordinator(
            driver: state.driver,
            notificationCenter: NotificationCenter()
        )
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator(audio: audio)

        await coordinator.start(using: transport)
        transport.emit(.state(.failed(.transport("连接失败"))))
        await waitUntil { state.activeValues == [true, false] }

        XCTAssertEqual(coordinator.state, .failed(.transport("连接失败")))
    }

    private func waitUntil(_ condition: @escaping @MainActor () -> Bool) async {
        for _ in 0..<200 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("等待条件超时")
    }

    private func makeAudioCoordinator() -> AudioSessionCoordinator {
        let driver = AudioSessionDriver(
            setCategory: { _, _, _ in },
            setActive: { _, _ in },
            overrideSpeaker: {},
            outputUsesBuiltInReceiver: { false }
        )
        return AudioSessionCoordinator(driver: driver, notificationCenter: NotificationCenter())
    }
}

@MainActor
private final class AudioDriverState {
    var activeValues: [Bool] = []

    var driver: AudioSessionDriver {
        AudioSessionDriver(
            setCategory: { _, _, _ in },
            setActive: { [weak self] active, _ in
                self?.activeValues.append(active)
            },
            overrideSpeaker: {},
            outputUsesBuiltInReceiver: { false }
        )
    }
}

@MainActor
final class FakeVoiceTransport: VoiceTransport {
    private(set) var stopCount = 0
    private(set) var mutedValues: [Bool] = []

    let events: AsyncStream<VoiceEvent>
    private let continuation: AsyncStream<VoiceEvent>.Continuation

    init() {
        (events, continuation) = AsyncStream.makeStream()
    }

    func emit(_ event: VoiceEvent) {
        continuation.yield(event)
    }

    func start() async {
        emit(.state(.connecting))
    }

    func stop() async {
        stopCount += 1
        emit(.state(.ended))
    }

    func setMuted(_ muted: Bool) {
        mutedValues.append(muted)
        emit(.muted(muted))
    }

    func interrupt() {}
    func finishListening() {}
    func retryCommand() {}
    func say(_ text: String) {}
    func handleInterruption(_ event: AudioInterruption) {}
    func handleRouteChange(_ event: AudioRouteChange) {}
}
