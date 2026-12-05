import Foundation

@MainActor
final class VolcanoVoiceTransport: VoiceTransport {
    let events: AsyncStream<VoiceEvent>

    private let continuation: AsyncStream<VoiceEvent>.Continuation
    private let service: VolcanoRealtimeService
    private let speaker: SpeechSpeaker
    private var pollTask: Task<Void, Never>?
    private var started = false
    private var lastState: VoiceSessionState?
    private var lastTranscript = ""
    private var lastReply = ""
    private var lastLevel: Double = -1
    private var lastPitch: Double = -1
    private var lastRetry = false
    private var lastMuted = false

    init(
        service: VolcanoRealtimeService,
        assistant: AssistantViewModel,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore,
        speaker: SpeechSpeaker
    ) {
        self.service = service
        self.speaker = speaker
        (events, continuation) = AsyncStream.makeStream()

        service.onVoiceQuery = { [weak assistant] text, context in
            guard let assistant else { return nil }
            return await assistant.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: false,
                speaker: speaker,
                voiceCall: true,
                autoConfirmWrites: true,
                voiceContext: context
            )
        }
    }

    func start() async {
        started = true
        startPolling()
        await service.start()
    }

    func stop() async {
        guard started else { return }
        started = false
        pollTask?.cancel()
        pollTask = nil
        speaker.stop()
        service.stop()
        continuation.yield(.state(.ended))
    }

    func setMuted(_ muted: Bool) {
        guard service.isMuted != muted else { return }
        service.toggleMute()
        continuation.yield(.muted(muted))
    }

    func interrupt() {
        service.interrupt()
    }

    func finishListening() {}

    func retryCommand() {
        service.retryLastAsCommand()
    }

    func say(_ text: String) {
        service.say(text)
    }

    func handleInterruption(_ event: AudioInterruption) {
        service.handleInterruption(event)
    }

    func handleRouteChange(_ event: AudioRouteChange) {
        service.handleRouteChange(event)
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                publishChanges()
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
        }
    }

    private func publishChanges() {
        let state = map(service.phase)
        if state != lastState {
            lastState = state
            continuation.yield(.state(state))
        }
        if service.transcript != lastTranscript {
            lastTranscript = service.transcript
            continuation.yield(.transcript(service.transcript))
        }
        if service.replyText != lastReply {
            lastReply = service.replyText
            continuation.yield(.reply(service.replyText))
        }
        if abs(service.level - lastLevel) >= 0.005 {
            lastLevel = service.level
            continuation.yield(.level(service.level))
        }
        if abs(service.pitch - lastPitch) >= 0.005 {
            lastPitch = service.pitch
            continuation.yield(.pitch(service.pitch))
        }
        if service.canRetryCommand != lastRetry {
            lastRetry = service.canRetryCommand
            continuation.yield(.retryAvailability(service.canRetryCommand))
        }
        if service.isMuted != lastMuted {
            lastMuted = service.isMuted
            continuation.yield(.muted(service.isMuted))
        }
    }

    private func map(_ phase: VolcanoRealtimeService.Phase) -> VoiceSessionState {
        switch phase {
        case .idle:
            return .idle
        case .connecting:
            return .connecting
        case .listening:
            return .listening
        case .thinking:
            return .thinking
        case .speaking:
            return .speaking
        case .ended:
            return .ended
        case .failed(let message):
            return .failed(.transport(message))
        }
    }
}
