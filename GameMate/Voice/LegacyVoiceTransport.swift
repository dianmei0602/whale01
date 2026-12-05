import Foundation
import UIKit

@MainActor
final class LegacyVoiceTransport: VoiceTransport {
    let events: AsyncStream<VoiceEvent>

    private let continuation: AsyncStream<VoiceEvent>.Continuation
    private let recognizer: SpeechRecognizer
    private let speaker: SpeechSpeaker
    private let model: AssistantViewModel
    private let settings: SettingsStore
    private let todos: TodoStore
    private let diary: DiaryStore

    private var state: VoiceSessionState = .idle
    private var loop: Task<Void, Never>?
    private var monitorTask: Task<Void, Never>?
    private var wasRecording = false
    private var isMuted = false
    private var started = false
    private var lastUser = ""

    init(
        recognizer: SpeechRecognizer,
        speaker: SpeechSpeaker,
        model: AssistantViewModel,
        settings: SettingsStore,
        todos: TodoStore,
        diary: DiaryStore
    ) {
        self.recognizer = recognizer
        self.speaker = speaker
        self.model = model
        self.settings = settings
        self.todos = todos
        self.diary = diary
        (events, continuation) = AsyncStream.makeStream()
    }

    func start() async {
        guard !started else { return }
        started = true
        UIApplication.shared.isIdleTimerDisabled = true
        recognizer.silenceInterval = 1.4
        startMonitor()
        await startListening()
    }

    func stop() async {
        guard started else { return }
        started = false
        UIApplication.shared.isIdleTimerDisabled = false
        loop?.cancel()
        loop = nil
        monitorTask?.cancel()
        monitorTask = nil
        recognizer.stop()
        speaker.stop()
        setState(.ended)
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        continuation.yield(.muted(muted))
        if muted {
            recognizer.stop()
        } else if state == .listening {
            Task { await startListening() }
        }
    }

    func interrupt() {
        loop?.cancel()
        loop = nil
        speaker.stop()
        if recognizer.isRecording {
            recognizer.stop()
        }
        Task { await startListening() }
    }

    func finishListening() {
        guard state == .listening else { return }
        recognizer.stop()
    }

    func retryCommand() {}

    func say(_ text: String) {
        speaker.speak(text)
    }

    func handleInterruption(_ event: AudioInterruption) {
        switch event {
        case .began:
            loop?.cancel()
            loop = nil
            speaker.stop()
            recognizer.stop()
            if state == .speaking || state == .thinking {
                setState(.listening)
            }
        case .ended(let shouldResume):
            guard shouldResume, started else { return }
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await startListening()
            }
        }
    }

    func handleRouteChange(_ event: AudioRouteChange) {
        guard started, state == .listening else { return }
        switch event {
        case .oldDeviceUnavailable, .newDeviceAvailable:
            recognizer.stop()
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await startListening()
            }
        case .other:
            break
        }
    }

    private func startMonitor() {
        monitorTask?.cancel()
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 80_000_000)
                guard let self, !Task.isCancelled else { return }

                self.continuation.yield(.level(self.recognizer.level))
                if self.recognizer.isRecording {
                    self.wasRecording = true
                } else if self.wasRecording {
                    self.wasRecording = false
                    await self.handleRecognitionStopped()
                }
            }
        }
    }

    private func handleRecognitionStopped() async {
        guard started, state == .listening, !isMuted else { return }
        let text = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)

        if text.isEmpty {
            guard recognizer.errorMessage == nil else {
                let failure: VoiceFailure = (recognizer.errorMessage ?? "").contains("权限")
                    ? .microphoneDenied
                    : .transport(recognizer.errorMessage ?? "语音识别不可用")
                setState(.failed(failure))
                return
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            if started, state == .listening {
                await startListening()
            }
            return
        }

        send(text)
    }

    private func startListening() async {
        guard started, state != .ended else { return }
        setState(.listening)
        wasRecording = false
        await recognizer.start()
        wasRecording = recognizer.isRecording
        if recognizer.errorMessage != nil, !recognizer.isRecording {
            let failure: VoiceFailure = (recognizer.errorMessage ?? "").contains("权限")
                ? .microphoneDenied
                : .transport(recognizer.errorMessage ?? "语音识别不可用")
            setState(.failed(failure))
        }
    }

    private func send(_ text: String) {
        lastUser = text
        continuation.yield(.transcript(text))
        continuation.yield(.reply(""))
        setState(.thinking)

        loop?.cancel()
        loop = Task { [weak self] in
            guard let self else { return }
            let reply = await model.send(
                text,
                settings: settings,
                todos: todos,
                diary: diary,
                speakReply: true,
                speaker: speaker,
                voiceCall: true,
                autoConfirmWrites: true
            )
            guard !Task.isCancelled else { return }

            let finalReply = reply ?? model.messages.last?.text ?? ""
            self.continuation.yield(.reply(finalReply))
            self.setState(.speaking)
            await self.waitForSpeech()
            guard !Task.isCancelled, self.started else { return }
            await self.startListening()
        }
    }

    private func waitForSpeech() async {
        var waited: Double = 0
        while speaker.isSpeaking && waited < 60 {
            try? await Task.sleep(nanoseconds: 300_000_000)
            waited += 0.3
        }
    }

    private func setState(_ next: VoiceSessionState) {
        state = next
        continuation.yield(.state(next))
    }
}
