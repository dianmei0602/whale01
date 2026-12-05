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

    /// 识别请求会在中途换新（说一句话停顿久了，Apple 会返回 isFinal），
    /// 音频线程和主线程都要碰它，所以用锁包起来
    private final class RequestBox: @unchecked Sendable {
        private let lock = NSLock()
        private var request: SFSpeechAudioBufferRecognitionRequest?

        func set(_ newValue: SFSpeechAudioBufferRecognitionRequest?) {
            lock.lock()
            request = newValue
            lock.unlock()
        }

        func append(_ buffer: AVAudioPCMBuffer) {
            lock.lock()
            request?.append(buffer)
            lock.unlock()
        }

        func end() {
            lock.lock()
            request?.endAudio()
            lock.unlock()
        }
    }

    private let box = RequestBox()
    private var task: SFSpeechRecognitionTask?
    private var taskToken = 0
    private var tapInstalled = false
    private var sessionActive = false

    private var startedAt = Date()
    private var lastVoiceAt = Date()
    private var silenceTask: Task<Void, Never>?
    /// 已经说完、被 Apple 判为 final 的部分，后面再说的接在它后面
    private var committed = ""
    /// 当前这一段识别任务的最后一条 partial，用来判断 Apple 是否偷偷开了新一段
    private var lastPartial = ""
    private var lastPartialAt = Date.distantPast

    /// 说完这么久没人说话才收尾。太短会出现「话还没说完就发出去了」
    var silenceInterval: TimeInterval = 2.5
    /// 一直没开口的话最多等这么久
    private let emptyTimeout: TimeInterval = 12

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
        committed = ""
        lastPartial = ""
        lastPartialAt = Date.distantPast
        errorMessage = nil

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            sessionActive = true

            beginTask()

            let input = audioEngine.inputNode
            let format = input.inputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let self else { return }
                self.box.append(buffer)

                guard let channel = buffer.floatChannelData?[0] else { return }
                let frames = Int(buffer.frameLength)
                guard frames > 0 else { return }
                var sum: Float = 0
                for index in 0..<frames {
                    let sample = channel[index]
                    sum += sample * sample
                }
                let rms = sqrt(sum / Float(frames))
                // 说话时 rms 大致在 0.01…0.15
                let normalized = min(1, Double(rms) * 9)
                Task { @MainActor in
                    self.applyLevel(normalized)
                }
            }
            tapInstalled = true

            audioEngine.prepare()
            try audioEngine.start()

            startedAt = Date()
            lastVoiceAt = Date()
            isRecording = true
            startSilenceMonitor()
        } catch {
            errorMessage = "录音启动失败：\(FriendlyError.text(error))"
            finishRecording()
        }
    }

    /// 新建一个识别任务，音频流不断，文字接着上一段
    private func beginTask() {
        guard let recognizer else { return }

        taskToken += 1
        let token = taskToken

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        box.set(request)

        task?.cancel()
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self, self.isRecording, token == self.taskToken else { return }

                if let result {
                    let partial = result.bestTranscription.formattedString
                    let now = Date()
                    let gap = now.timeIntervalSince(self.lastPartialAt)

                    // 有时 Apple 停顿后不返回 final，而是直接从新一段开始给 partial。
                    // 这时如果不把上一段并进 committed，之前说的话就会被新 partial 整段替换。
                    let extendsPrevious = self.isSameSegment(self.lastPartial, partial)
                    if !self.lastPartial.isEmpty, !extendsPrevious, gap > 0.6 {
                        if !self.committed.hasSuffix(self.lastPartial) {
                            self.committed += self.lastPartial
                        }
                        self.lastPartial = ""
                    }

                    let full = self.committed + partial
                    self.lastPartial = partial
                    self.lastPartialAt = now

                    if full != self.transcript {
                        self.transcript = full
                        self.lastVoiceAt = Date()
                    }

                    if result.isFinal {
                        // Apple 以为说完了：把这段存下来，接着听下一段
                        self.committed = full
                        self.lastPartial = ""
                        self.lastPartialAt = now
                        self.transcript = full
                        self.lastVoiceAt = Date()
                        self.beginTask()
                        return
                    }
                }

                if error != nil {
                    self.finishRecording()
                }
            }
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

        taskToken += 1
        box.end()
        box.set(nil)
        task?.cancel()
        task = nil
        isRecording = false

        // 只有真正启动过录音会话才去停它；否则会把正在播的音乐一起掐掉
        if sessionActive {
            sessionActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// 判断两条 partial 是否还是同一段话：忽略标点和空白后，看是否有足够长的公共前缀。
    /// 用前缀判断是为了避免 Apple 在句子里补标点时，被误判成新的一段而重复拼接。
    private func isSameSegment(_ old: String, _ new: String) -> Bool {
        func normalized(_ text: String) -> [Unicode.Scalar] {
            text.unicodeScalars.filter { scalar in
                !CharacterSet.whitespacesAndNewlines.contains(scalar)
                    && !CharacterSet.punctuationCharacters.contains(scalar)
            }
        }

        let lhs = normalized(old)
        let rhs = normalized(new)
        guard !lhs.isEmpty, !rhs.isEmpty else { return true }

        let shared = min(lhs.count, rhs.count)
        if lhs.prefix(shared).elementsEqual(rhs.prefix(shared)) { return true }

        var common = 0
        while common < shared, lhs[common] == rhs[common] {
            common += 1
        }
        return common >= max(2, shared / 2)
    }

    private func applyLevel(_ value: Double) {
        level = value
        if value > 0.06 { lastVoiceAt = Date() }
    }

    /// 说完了就自动收尾：有内容且安静足够久，或者开了口一直没人说话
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
                if !spokeSomething && elapsed > self.emptyTimeout {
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