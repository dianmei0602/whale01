import Foundation
import Speech
import AVFoundation
import Observation

@MainActor
@Observable
final class SpeechRecognizer {
    var isRecording = false
    var transcript = ""
    var errorMessage: String?
    /// 0…1 的实时音量，界面上的光球靠它起伏
    var level: Double = 0

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var sessionActive = false
    private var startedAt = Date()
    private var lastVoiceAt = Date()
    private var silenceTask: Task<Void, Never>?

    /// 说完这么久没有新声音就自动收尾，像 Siri 那样不用手动点
    private let silenceInterval: TimeInterval = 1.5

    func start() async {
        guard !isRecording else { return }

        let authorized = await requestAuthorization()
        guard authorized else {
            errorMessage = "没有麦克风或语音识别权限，可以到系统设置里开启"
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "语音识别暂不可用，请稍后再试"
            return
        }

        stop()
        transcript = ""
        errorMessage = nil

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            sessionActive = true

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true
            }
            self.request = request

            let input = audioEngine.inputNode
            let format = input.inputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                request.append(buffer)
                guard let channel = buffer.floatChannelData?[0] else { return }
                let frames = Int(buffer.frameLength)
                guard frames > 0 else { return }
                var sum: Float = 0
                for index in 0..<frames {
                    let sample = channel[index]
                    sum += sample * sample
                }
                let rms = sqrt(sum / Float(frames))
                // 说话时 rms 大致在 0.01…0.15，乘一个系数压到 0…1 给光球用
                let normalized = min(1, Double(rms) * 9)
                Task { @MainActor in
                    self?.applyLevel(normalized)
                }
            }
            tapInstalled = true

            audioEngine.prepare()
            try audioEngine.start()

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        self.finishRecording()
                    }
                }
            }

            startedAt = Date()
            lastVoiceAt = Date()
            isRecording = true
            startSilenceMonitor()
        } catch {
            errorMessage = "录音启动失败：\(FriendlyError.text(error))"
            finishRecording()
        }
    }

    /// 停止录音并返回当前识别结果
    @discardableResult
    func stop() -> String {
        finishRecording()
        return transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func finishRecording() {
        silenceTask?.cancel()
        silenceTask = nil
        level = 0
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        // 不论引擎是否跑起来过，只要装过 tap 就必须摘掉，
        // 否则下一次 installTap 会抛 ObjC 异常直接崩溃
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isRecording = false
        // 只有真正启动过录音会话才去停它；否则会把正在播的音乐一起掐掉
        if sessionActive {
            sessionActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func applyLevel(_ value: Double) {
        level = value
        if value > 0.12 { lastVoiceAt = Date() }
    }

    /// 说完了就自动收尾：有内容且安静 Siri 那么久，或者开了口半天没人说话
    private func startSilenceMonitor() {
        silenceTask?.cancel()
        silenceTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard let self, self.isRecording else { return }

                let quiet = Date().timeIntervalSince(self.lastVoiceAt)
                let elapsed = Date().timeIntervalSince(self.startedAt)
                let spokeSomething = !self.transcript.isEmpty

                if spokeSomething && quiet > self.silenceInterval {
                    self.finishRecording()
                    return
                }
                if elapsed > 8 {
                    self.finishRecording()
                    return
                }
            }
        }
    }

    private func requestAuthorization() async -> Bool {
        let speechStatus = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}