import Foundation
import AVFoundation

/// 有讯飞密钥就用讯飞在线合成（默认发音人 x4_yezi），没有就退回系统朗读。
/// 长回答按句合成、边合成边播，第一句不用等整段。
@MainActor
final class SpeechSpeaker: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var synthesis: Task<Void, Never>?
    private var pendingText = ""
    private var playbackContinuation: CheckedContinuation<Bool, Never>?

    private(set) var isSpeaking = false
    /// 当前在读的原文，用来判断长按的是不是同一条
    private(set) var currentText = ""

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        stop()
        AudioSession.activatePlayback()
        pendingText = text
        currentText = text

        guard let credentials = IFlytekCredentials.load() else {
            speakWithSystem(text)
            return
        }

        isSpeaking = true
        synthesis = Task { [weak self] in
            guard let self else { return }
            var playedAny = false

            for chunk in IFlytekTTS.chunks(of: text) {
                if Task.isCancelled { return }
                do {
                    let audio = try await IFlytekTTS.synthesize(chunk, credentials: credentials)
                    if Task.isCancelled { return }
                    let finished = await self.playAndWait(audio)
                    playedAny = true
                    if !finished {
                        self.isSpeaking = false
                        return
                    }
                    if Task.isCancelled { return }
                } catch {
                    if Task.isCancelled { return }
                    // 第一句就失败：整段退回系统朗读，别让用户什么都听不到
                    if !playedAny {
                        self.isSpeaking = false
                        self.speakWithSystem(text)
                    }
                    return
                }
            }

            if !Task.isCancelled {
                self.isSpeaking = false
            }
        }
    }

    private func playAndWait(_ data: Data) async -> Bool {
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            self.player = player
            guard player.play() else { return false }

            return await withCheckedContinuation { continuation in
                playbackContinuation = continuation
            }
        } catch {
            return false
        }
    }

    private func speakWithSystem(_ text: String) {
        isSpeaking = true
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesis?.cancel()
        synthesis = nil
        player?.stop()
        player = nil
        synthesizer.stopSpeaking(at: .immediate)
        resumePlayback(finished: false)
        isSpeaking = false
        currentText = ""
    }

    private func resumePlayback(finished: Bool) {
        guard let continuation = playbackContinuation else { return }
        playbackContinuation = nil
        continuation.resume(returning: finished)
    }

    // MARK: - 播完收尾

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.player = nil
            self.resumePlayback(finished: flag)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
