import Foundation
import AVFoundation

/// 有讯飞密钥就用讯飞在线合成（默认发音人 x4_yezi），没有就退回系统朗读
@MainActor
final class SpeechSpeaker: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var synthesis: Task<Void, Never>?
    private var pendingText = ""
    private(set) var isSpeaking = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        stop()
        AudioSession.activatePlayback()
        pendingText = text

        guard let credentials = IFlytekCredentials.load() else {
            speakWithSystem(text)
            return
        }

        isSpeaking = true
        synthesis = Task { [weak self] in
            do {
                let audio = try await IFlytekTTS.synthesize(text, credentials: credentials)
                if Task.isCancelled { return }
                await MainActor.run { self?.play(audio) }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    self?.isSpeaking = false
                    self?.speakWithSystem(text)
                }
            }
        }
    }

    private func play(_ data: Data) {
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            self.player = player
            player.play()
        } catch {
            isSpeaking = false
            speakWithSystem(pendingText)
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
        isSpeaking = false
    }

    // MARK: - 播完收尾

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
