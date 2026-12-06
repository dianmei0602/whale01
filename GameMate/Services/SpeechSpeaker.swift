import Foundation
import Observation

/// 全部文本朗读统一走火山实时语音的 TTS，不再使用系统合成器或讯飞。
/// 长文本按句切分，上一段播完后再让同一个火山会话念下一段。
@MainActor
@Observable
final class SpeechSpeaker {
    private let engine = VolcanoRealtimeService()
    private var sequenceTask: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var chunks: [String] = []
    private var streamBuffer = ""
    private var streamOpen = false

    private(set) var isSpeaking = false
    /// 已请求朗读、但火山第一段 TTS 还没开始
    private(set) var isPreparing = false
    private(set) var isPaused = false
    /// 当前在读的原文，用来判断长按的是不是同一条
    private(set) var currentText = ""

    init() {
        engine.onReadAloudStarted = { [weak self] in
            self?.handleChunkStarted()
        }
        engine.onReadAloudFinished = { [weak self] in
            self?.handleChunkFinished()
        }
    }

    func speak(_ text: String) {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }

        stop()
        AudioSession.activatePlayback()
        currentText = normalized
        chunks = Self.splitForSpeech(normalized)
        isPreparing = true

        sequenceTask = Task { [weak self] in
            guard let self else { return }
            guard await self.prepareEngine() else {
                self.finishWithFailure()
                return
            }
            self.playNextChunk()
        }
    }

    // MARK: - 流式文本

    func beginStream() {
        stop()
        AudioSession.activatePlayback()
        streamOpen = true
        streamBuffer = ""
        currentText = ""
    }

    func feedStream(_ chunk: String) {
        guard streamOpen, !chunk.isEmpty else { return }
        currentText += chunk
        streamBuffer += chunk
        isSpeaking = true
    }

    func endStream() {
        guard streamOpen else { return }
        streamOpen = false
        let text = streamBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        streamBuffer = ""
        if text.isEmpty {
            isSpeaking = false
        } else {
            speak(text)
        }
    }

    // MARK: - 播放控制

    func stop() {
        sequenceTask?.cancel()
        sequenceTask = nil
        watchdog?.cancel()
        watchdog = nil
        chunks.removeAll()
        streamBuffer = ""
        streamOpen = false
        engine.stop()
        isSpeaking = false
        isPreparing = false
        isPaused = false
        currentText = ""
    }

    func pause() {
        guard isSpeaking, !isPaused else { return }
        isPaused = true
        engine.pauseReadAloud()
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        engine.resumeReadAloud()
    }

    // MARK: - 火山会话

    private func prepareEngine() async -> Bool {
        switch engine.phase {
        case .listening:
            return true
        case .failed:
            return false
        default:
            break
        }

        await engine.start(mode: .readAloud)

        for _ in 0..<150 {
            if Task.isCancelled { return false }
            switch engine.phase {
            case .listening:
                return true
            case .failed:
                return false
            default:
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        return false
    }

    private func playNextChunk() {
        guard !chunks.isEmpty else {
            finishSequence()
            return
        }

        let chunk = chunks.removeFirst()
        isPreparing = true
        isSpeaking = false
        engine.say(chunk)
        startWatchdog(for: chunk)
    }

    private func handleChunkStarted() {
        guard !currentText.isEmpty else { return }
        isPreparing = false
        isSpeaking = true
    }

    private func handleChunkFinished() {
        watchdog?.cancel()
        watchdog = nil
        isSpeaking = false
        isPreparing = false

        if chunks.isEmpty {
            finishSequence()
        } else {
            playNextChunk()
        }
    }

    private func startWatchdog(for chunk: String) {
        watchdog?.cancel()
        let timeout = min(90, max(20, Double(chunk.count) * 0.45))
        watchdog = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            guard let self, !Task.isCancelled, !self.isPaused else { return }
            self.finishWithFailure()
        }
    }

    private func finishSequence() {
        watchdog?.cancel()
        watchdog = nil
        sequenceTask?.cancel()
        sequenceTask = nil
        chunks.removeAll()
        engine.stop()
        isSpeaking = false
        isPreparing = false
        isPaused = false
    }

    private func finishWithFailure() {
        finishSequence()
    }

    private static func splitForSpeech(_ text: String) -> [String] {
        let punctuation = Set("。！？!?；;\n")
        var result: [String] = []
        var current = ""

        for character in text {
            current.append(character)
            if current.count >= 180 || punctuation.contains(character) {
                let piece = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty { result.append(piece) }
                current = ""
            }
        }

        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { result.append(tail) }
        return result
    }
}
