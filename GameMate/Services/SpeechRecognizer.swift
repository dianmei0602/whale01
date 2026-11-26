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

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var sessionActive = false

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
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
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

            isRecording = true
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