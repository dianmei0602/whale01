import Foundation
import Observation

@MainActor
@Observable
final class VoiceSessionCoordinator {
    private(set) var state: VoiceSessionState = .idle
    private(set) var transcript = ""
    private(set) var reply = ""
    private(set) var level: Double = 0
    private(set) var pitch: Double = 0.5
    private(set) var isMuted = false
    private(set) var canRetryCommand = false

    private var transport: VoiceTransport?
    private var eventTask: Task<Void, Never>?
    private var generation = 0
    private var audioOwned = false
    private var transportStopped = true
    private let audio: AudioSessionCoordinator

    var isSpeaking: Bool { state == .speaking }
    var isActive: Bool { state.isActive }

    init(audio: AudioSessionCoordinator = .shared) {
        self.audio = audio
    }

    func start(using transport: VoiceTransport) async {
        await stopCurrentTransport(emitEnded: false)

        generation += 1
        let currentGeneration = generation
        self.transport = transport
        transportStopped = false
        state = .connecting
        transcript = ""
        reply = ""
        level = 0
        pitch = 0.5
        isMuted = false
        canRetryCommand = false

        do {
            try audio.activateVoice()
            audioOwned = true
        } catch {
            state = .failed(.audioUnavailable(FriendlyError.text(error)))
            transportStopped = true
            self.transport = nil
            return
        }

        bindAudioNotifications(to: transport)
        eventTask = Task { [weak self, weak transport] in
            guard let self, let transport else { return }
            for await event in transport.events {
                guard !Task.isCancelled, currentGeneration == self.generation else { return }
                self.apply(event)
            }
        }

        await transport.start()
    }

    func restart() async {
        guard let transport else { return }
        state = .connecting
        transcript = ""
        reply = ""
        canRetryCommand = false

        if !audioOwned {
            do {
                try audio.activateVoice()
                audioOwned = true
            } catch {
                state = .failed(.audioUnavailable(FriendlyError.text(error)))
                return
            }
        }

        transportStopped = false
        await transport.start()
    }

    func toggleMute() {
        guard let transport else { return }
        let next = !isMuted
        isMuted = next
        transport.setMuted(next)
    }

    func interrupt() {
        transport?.interrupt()
    }

    func finishListening() {
        transport?.finishListening()
    }

    func retryCommand() {
        transport?.retryCommand()
    }

    func say(_ text: String) {
        transport?.say(text)
    }

    func hangUp() async {
        await stopCurrentTransport(emitEnded: true)
    }

    private func apply(_ event: VoiceEvent) {
        switch event {
        case .state(let next):
            state = next
            if next.isTerminal {
                releaseAudio()
            }
        case .transcript(let text):
            transcript = text
        case .reply(let text):
            reply = text
        case .level(let value):
            level = value
        case .pitch(let value):
            pitch = value
        case .retryAvailability(let available):
            canRetryCommand = available
        case .muted(let muted):
            isMuted = muted
        }
    }

    private func bindAudioNotifications(to transport: VoiceTransport) {
        audio.onInterruption = { [weak transport] event in
            transport?.handleInterruption(event)
        }
        audio.onRouteChange = { [weak transport] event in
            transport?.handleRouteChange(event)
        }
    }

    private func stopCurrentTransport(emitEnded: Bool) async {
        eventTask?.cancel()
        eventTask = nil
        audio.onInterruption = nil
        audio.onRouteChange = nil

        if !transportStopped, let transport {
            transportStopped = true
            await transport.stop()
        }

        releaseAudio()
        transport = nil

        if emitEnded {
            state = .ended
        }
    }

    private func releaseAudio() {
        guard audioOwned else { return }
        audioOwned = false
        audio.deactivateVoice()
    }
}
