import Foundation
import AVFoundation
import Observation
import UIKit

// MARK: - 凭证

enum VolcanoConfig {
    static let appIDKey = "volc.appID"
    static let accessTokenKey = "volc.accessToken"

    /// 用户自己填的优先；没填过才用包里预置的。
    static var appID: String? {
        normalized(KeychainStore.read(appIDKey)) ?? normalized(bundled?["appid"])
    }

    static var accessToken: String? {
        normalized(KeychainStore.read(accessTokenKey)) ?? normalized(bundled?["accessToken"])
    }

    /// 是否在设置里手动填过（区别于内置兜底）。
    static var hasManualCredentials: Bool {
        normalized(KeychainStore.read(appIDKey)) != nil
    }

    /// 当前凭证来自哪里，设置页用来提示。
    static var sourceDescription: String {
        if normalized(KeychainStore.read(appIDKey)) != nil { return "手动填写" }
        if normalized(bundled?["appid"]) != nil { return "App 内置" }
        return "未配置"
    }

    private static func normalized(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static var bundled: [String: String]? {
        guard let url = Bundle.main.url(forResource: "VolcanoConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
              ) as? [String: String] else {
            return nil
        }
        return plist
    }

    static var isConfigured: Bool {
        guard let appID, let token = accessToken else { return false }
        return !appID.isEmpty && !token.isEmpty
    }

    static func save(appID: String, accessToken: String) -> Bool {
        let id = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !token.isEmpty else { return false }
        return KeychainStore.save(id, for: appIDKey)
            && KeychainStore.save(token, for: accessTokenKey)
    }

    static func clear() {
        KeychainStore.delete(appIDKey)
        KeychainStore.delete(accessTokenKey)
    }
}

// MARK: - 服务

@MainActor
@Observable
final class VolcanoRealtimeService {
    enum Mode: Equatable {
        case dialogue
        case dictation
        case readAloud
    }

    enum Phase: Equatable {
        case idle
        case connecting
        case listening
        case thinking
        case speaking
        case ended
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var transcript = ""
    private(set) var replyText = ""
    private(set) var level: Double = 0
    /// 0…1 的音调位置：低音偏左，高音偏右
    private(set) var pitch: Double = 0.5
    private(set) var isMuted = false
    private(set) var errorMessage: String?
    /// 最近一句被识别出来的用户原话，供「没执行？重试」使用
    private(set) var lastUtterance = ""
    /// 这句是否已经交给本地工具链处理过
    private(set) var lastWasCommand = false
    /// 转写模式下，服务端已经完成这一句话的 ASR
    private(set) var dictationFinished = false
    /// 最近几轮已完成的语音对话，供本地工具链理解「刚才」「这段」
    private(set) var recentTurns: [VoiceTurn] = []
    private var pendingTurnUser = ""
    private var mode: Mode = .dialogue

    var voiceContext: VoiceContext {
        VoiceContext(
            turns: recentTurns,
            lastAssistantReply: recentTurns.last?.assistant ?? ""
        )
    }

    var canRetryCommand: Bool {
        guard !lastUtterance.isEmpty, !lastWasCommand else { return false }
        switch phase {
        case .listening, .speaking: return true
        default: return false
        }
    }

    /// 语音里下的指令交给本地工具链处理，返回要念给用户的回答
    var onVoiceQuery: (@MainActor (String, VoiceContext) async -> String?)?
    /// 全局朗读使用：火山这一句 TTS 已经开始播放/已经播完
    var onReadAloudStarted: (@MainActor () -> Void)?
    var onReadAloudFinished: (@MainActor () -> Void)?

    private let audio = VolcanoAudioIO()
    private var socket: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var receiveTask: Task<Void, Never>?
    private var sendTask: Task<Void, Never>?
    private var sendContinuation: AsyncStream<Data>.Continuation?
    private var connectTimeout: Task<Void, Never>?
    private var idleTask: Task<Void, Never>?
    private var commandTask: Task<Void, Never>?
    /// 用户主动打断后，先压住服务端这一轮剩下的 TTS
    private var userInterrupted = false
    private var interruptTimeout: Task<Void, Never>?

    private var sessionID = UUID().uuidString
    private var sessionStarted = false
    private var suppressAudio = false
    private var sentenceAudio = Data()
    /// 这句指令已经交给本地工具链，火山自己生成的那段回答不要播、也不要点字幕
    private var commandMode = false
    /// 本地回答已经发出去，等它的第一句 TTS 开始再放声音
    private var awaitingSayHello = false
    private var sayHelloTimeout: Task<Void, Never>?
    var isSpeaking: Bool { phase == .speaking }
    var isActive: Bool {
        switch phase {
        case .connecting, .listening, .thinking, .speaking: return true
        default: return false
        }
    }

    /// 设置页用：只握手，不开会话，验证 APP ID / Access Token
    static func testConnection(appID: String, accessToken: String) async -> String {
        let appID = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !appID.isEmpty, !token.isEmpty else { return "请先填写 APP ID 和 Access Token" }
        guard let url = URL(string: "wss://openspeech.bytedance.com/api/v3/realtime/dialogue") else {
            return "地址无效"
        }

        var request = URLRequest(url: url)
        request.setValue(appID, forHTTPHeaderField: "X-Api-App-ID")
        request.setValue(token, forHTTPHeaderField: "X-Api-Access-Key")
        request.setValue("volc.speech.dialog", forHTTPHeaderField: "X-Api-Resource-Id")
        request.setValue("PlgvMymc7f3tQnJ6", forHTTPHeaderField: "X-Api-App-Key")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Api-Connect-Id")

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration)
        let socket = session.webSocketTask(with: request)
        socket.resume()
        defer {
            socket.cancel(with: .normalClosure, reason: nil)
            session.invalidateAndCancel()
        }

        do {
            try await socket.send(.data(VolcanoProtocol.encode(event: 1)))
            let message = try await withThrowingTaskGroup(of: URLSessionWebSocketTask.Message.self) { group in
                group.addTask { try await socket.receive() }
                group.addTask {
                    try await Task.sleep(nanoseconds: 10_000_000_000)
                    throw VolcanoTestError.timeout
                }
                guard let first = try await group.next() else {
                    throw VolcanoTestError.timeout
                }
                group.cancelAll()
                return first
            }

            let data: Data
            switch message {
            case .data(let value): data = value
            case .string(let text): data = Data(text.utf8)
            @unknown default: return "返回格式异常"
            }
            guard let frame = VolcanoProtocol.parse(data), frame.event == 50 else {
                return "握手返回异常"
            }
            return "连接成功"
        } catch {
            return describe(error, prefix: "连接失败")
        }
    }

    private static func describe(_ error: Error, prefix: String) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .badServerResponse, .userAuthenticationRequired, .userCancelledAuthentication:
                return "\(prefix)：火山鉴权失败，检查 APP ID / Access Token"
            default:
                break
            }
        }
        return "\(prefix)：\(FriendlyError.text(error))"
    }

    func start(mode: Mode = .dialogue) async {
        self.mode = mode
        guard VolcanoConfig.isConfigured,
              let appID = VolcanoConfig.appID,
              let token = VolcanoConfig.accessToken else {
            fail("还没有配置火山实时语音的 APP ID 和 Access Token")
            return
        }
        guard let url = URL(string: "wss://openspeech.bytedance.com/api/v3/realtime/dialogue") else {
            fail("实时语音地址无效")
            return
        }

        reset()
        phase = .connecting
        UIApplication.shared.isIdleTimerDisabled = true

        if mode != .readAloud {
            guard await requestMicrophone() else {
                fail("没有麦克风权限，请到系统设置里开启")
                return
            }
        }

        do {
            try audio.prepare()
        } catch {
            fail("音频初始化失败：\(FriendlyError.text(error))")
            return
        }

        audio.onChunk = { [weak self] data in
            Task { @MainActor in self?.sendAudio(data) }
        }
        audio.onLevel = { [weak self] value in
            Task { @MainActor in
                // 原始电平每 50ms 跳一次，直接喂给动画会一顿一顿；做个低通
                guard let self else { return }
                self.level += (value - self.level) * 0.28
            }
        }
        audio.onPitch = { [weak self] value in
            Task { @MainActor in
                guard let self else { return }
                self.pitch += (value - self.pitch) * 0.30
            }
        }
        audio.onPlaybackIdle = { [weak self] in
            self?.handlePlaybackIdle()
        }

        var request = URLRequest(url: url)
        request.setValue(appID, forHTTPHeaderField: "X-Api-App-ID")
        request.setValue(token, forHTTPHeaderField: "X-Api-Access-Key")
        request.setValue("volc.speech.dialog", forHTTPHeaderField: "X-Api-Resource-Id")
        request.setValue("PlgvMymc7f3tQnJ6", forHTTPHeaderField: "X-Api-App-Key")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Api-Connect-Id")

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration)
        let task = session.webSocketTask(with: request)
        urlSession = session
        socket = task
        task.resume()

        startSendLoop()
        startReceiveLoop()
        enqueue(VolcanoProtocol.encode(event: 1))

        connectTimeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard let self, !Task.isCancelled else { return }
            if case .connecting = self.phase {
                self.fail("连接火山实时语音超时")
            }
        }
    }

    func toggleMute() {
        isMuted.toggle()
        if isMuted { level = 0 }
    }

    func interrupt() {
        // 服务端不会因为本地停止播放就停止生成；在它这一轮结束前
        // 持续压住 550/350/352，否则打断后 TTS 马上又会续上。
        userInterrupted = true
        commandTask?.cancel()
        commandTask = nil
        commandMode = false
        awaitingSayHello = false
        sayHelloTimeout?.cancel()
        sayHelloTimeout = nil
        suppressAudio = true
        sentenceAudio.removeAll()
        audio.stopPlayback()
        if phase == .speaking || phase == .thinking {
            phase = .listening
        }

        interruptTimeout?.cancel()
        interruptTimeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.userInterrupted = false
        }
    }

    func stop() {
        UIApplication.shared.isIdleTimerDisabled = false
        commandTask?.cancel()
        commandTask = nil
        commandMode = false
        awaitingSayHello = false
        userInterrupted = false
        interruptTimeout?.cancel()
        interruptTimeout = nil
        sayHelloTimeout?.cancel()
        sayHelloTimeout = nil
        connectTimeout?.cancel()
        connectTimeout = nil
        idleTask?.cancel()
        idleTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        sendContinuation?.finish()
        sendContinuation = nil
        sendTask?.cancel()
        sendTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        audio.stop()
        phase = .ended
    }

    // MARK: - 系统音频中断与路由

    func handleInterruption(_ event: AudioInterruption) {
        switch event {
        case .began:
            audio.stopPlayback()
            audio.suspendCapture()
            if phase == .speaking || phase == .thinking {
                phase = .listening
            }
        case .ended(let shouldResume):
            guard shouldResume, isActive else { return }
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard let self, self.isActive else { return }
                try? self.audio.prepare()
                await self.startCaptureWithRetry()
            }
        }
    }

    func handleRouteChange(_ event: AudioRouteChange) {
        guard isActive else { return }
        switch event {
        case .oldDeviceUnavailable:
            audio.stopPlayback()
            audio.suspendCapture()
            restartCaptureSoon()
        case .newDeviceAvailable:
            audio.suspendCapture()
            restartCaptureSoon()
        case .other:
            break
        }
    }

    private func restartCaptureSoon() {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self, self.isActive else { return }
            try? self.audio.prepare()
            await self.startCaptureWithRetry()
        }
    }

    // MARK: - 收发

    private func startSendLoop() {
        let (stream, continuation) = AsyncStream<Data>.makeStream(bufferingPolicy: .unbounded)
        sendContinuation = continuation
        sendTask = Task { [weak self] in
            for await data in stream {
                guard let self, let socket = self.socket else { break }
                do {
                    try await socket.send(.data(data))
                } catch {
                    if Task.isCancelled { break }
                    self.fail(Self.describe(error, prefix: "发送失败"))
                    break
                }
            }
        }
    }

    private func startReceiveLoop() {
        guard let socket = socket else { return }
        // 收包和拆帧放到后台，避免实时语音的二进制帧在主线程排队卡界面
        receiveTask = Task.detached(priority: .userInitiated) { [weak self, socket] in
            while !Task.isCancelled {
                do {
                    let message = try await socket.receive()
                    let data: Data?
                    switch message {
                    case .data(let value):
                        data = value
                    case .string(let text):
                        data = text.data(using: .utf8)
                    @unknown default:
                        data = nil
                    }
                    guard let data, let frame = VolcanoProtocol.parse(data) else { continue }
                    await self?.handle(frame)
                } catch {
                    if !Task.isCancelled {
                        await self?.handleReceiveFailure(error)
                    }
                    break
                }
            }
        }
    }

    private func handleReceiveFailure(_ error: Error) {
        fail(Self.describe(error, prefix: "连接断开"))
    }

    private func enqueue(_ data: Data) {
        sendContinuation?.yield(data)
    }

    private func sendAudio(_ data: Data) {
        guard sessionStarted, !data.isEmpty else { return }

        // 半双工：它说话时不要把麦克风送上去，否则扬声器的声音会被
        // 服务端 ASR 当成用户插话，导致自己的回答被切断后重新生成。
        let payload: Data
        if isMuted || phase == .speaking {
            payload = Data(repeating: 0, count: data.count)
        } else {
            payload = data
        }
        enqueue(VolcanoProtocol.audio(payload, sessionID: sessionID))
    }

    private func handle(_ frame: VolcanoFrame) {
        if frame.messageType == 0b1111 {
            let message = VolcanoProtocol.json(frame.payload)
                .flatMap { $0["error"] as? String }
                ?? String(data: frame.payload, encoding: .utf8)
                ?? "实时语音返回错误"
            fail(message)
            return
        }

        guard let event = frame.event else { return }

        switch event {
        case 50: // ConnectionStarted
            sendStartSession()

        case 150: // SessionStarted
            sessionStarted = true
            connectTimeout?.cancel()
            connectTimeout = nil
            phase = .listening
            if mode != .readAloud {
                Task { [weak self] in
                    await self?.startCaptureWithRetry()
                }
            }

        case 450: // 用户开口，先停掉本地播报
            commitVoiceTurn()
            commandTask?.cancel()
            commandTask = nil
            commandMode = false
            awaitingSayHello = false
            userInterrupted = false
            interruptTimeout?.cancel()
            interruptTimeout = nil
            sayHelloTimeout?.cancel()
            sayHelloTimeout = nil
            suppressAudio = true
            sentenceAudio.removeAll()
            audio.stopPlayback()
            transcript = ""
            replyText = ""
            phase = .listening

        case 451: // ASRResponse
            if let object = VolcanoProtocol.json(frame.payload),
               let results = object["results"] as? [[String: Any]],
               let text = results.first?["text"] as? String,
               !text.isEmpty {
                transcript = text
                phase = .listening
            }

        case 459: // ASREnded
            let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                lastUtterance = text
                lastWasCommand = false
                pendingTurnUser = text
            }
            if mode == .dictation {
                dictationFinished = !text.isEmpty
                phase = .ended
                return
            }
            if !text.isEmpty, onVoiceQuery != nil, VoiceCommandRouter.shouldRoute(text) {
                runVoiceCommand(text)
            } else if replyText.isEmpty {
                phase = .thinking
            }

        case 553: // 文本问题确认
            guard mode != .dictation else { return }
            replyText = ""
            phase = .thinking

        case 559: // 这一轮对话文本结束，先把上下文收好
            commitVoiceTurn()

        case 550: // 回复文本
            guard mode != .dictation, !commandMode, !userInterrupted else { return }
            if let object = VolcanoProtocol.json(frame.payload),
               let text = object["content"] as? String {
                suppressAudio = false
                replyText += text
                phase = .speaking
            }

        case 350: // 一句 TTS 开始
            guard mode != .dictation, !userInterrupted else { return }
            if awaitingSayHello {
                awaitingSayHello = false
                sayHelloTimeout?.cancel()
                sayHelloTimeout = nil
                commandMode = false
                suppressAudio = false
                sentenceAudio.removeAll()
                onReadAloudStarted?()
            }
            guard !commandMode else { return }
            suppressAudio = false
            sentenceAudio.removeAll()
            phase = .speaking

        case 352: // TTS 音频
            if mode != .dictation, !suppressAudio, !commandMode, !userInterrupted, !frame.payload.isEmpty {
                sentenceAudio.append(frame.payload)
                phase = .speaking
            }

        case 351: // 一句 TTS 结束，整句交给播放器，避免 20ms 一断
            if mode != .dictation, !commandMode, !userInterrupted { flushSentenceAudio() }

        case 359: // 这一轮结束
            guard mode != .dictation else { return }
            commitVoiceTurn()
            userInterrupted = false
            interruptTimeout?.cancel()
            interruptTimeout = nil
            guard !commandMode else { return }
            suppressAudio = false
            flushSentenceAudio()
            if audio.isPlaying {
                phase = .speaking
            } else {
                phase = .listening
            }

        case 153, 599: // SessionFailed / DialogCommonError
            let message = VolcanoProtocol.json(frame.payload)
                .flatMap { $0["message"] as? String }
                ?? "实时语音会话失败"
            fail(message)

        case 51, 52:
            fail("实时语音连接已断开")

        default:
            break
        }
    }

    private func commitVoiceTurn() {
        let user = pendingTurnUser.trimmingCharacters(in: .whitespacesAndNewlines)
        let assistant = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !assistant.isEmpty else { return }

        let turn = VoiceTurn(user: user, assistant: assistant)
        if recentTurns.last != turn {
            recentTurns.append(turn)
            if recentTurns.count > 3 {
                recentTurns.removeFirst(recentTurns.count - 3)
            }
        }
        pendingTurnUser = ""
    }

    /// 用户发现刚才那句其实是要 App 做事时，手动再走一次本地工具链
    func retryLastAsCommand() {
        let text = lastUtterance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, phase != .connecting else { return }
        runVoiceCommand(text)
    }

    /// 这句是 App 指令：让服务端别自己答，交给本地工具链执行后再用同一套音色念出来
    private func runVoiceCommand(_ text: String) {
        lastWasCommand = true
        lastUtterance = text
        commandMode = true
        suppressAudio = true
        sentenceAudio.removeAll()
        audio.stopPlayback()
        replyText = ""
        phase = .thinking

        commandTask?.cancel()
        commandTask = Task { [weak self] in
            guard let self else { return }
            let answer = await self.onVoiceQuery?(text, self.voiceContext)
            guard !Task.isCancelled, self.isActive else { return }
            let trimmed = answer?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if trimmed.isEmpty {
                // 处理失败时让「重试」入口重新出现
                self.lastWasCommand = false
            }
            let reply = trimmed.isEmpty ? "这个我没处理成功，可以点上面的按钮再试一次。" : trimmed
            self.speak(reply)
        }
    }

    /// 界面按钮触发的短播报
    func say(_ text: String) {
        speak(text)
    }

    func pauseReadAloud() {
        audio.pausePlayback()
    }

    func resumeReadAloud() {
        audio.resumePlayback()
    }

    /// 用火山自己的 TTS 念本地生成的回答
    private func speak(_ text: String) {
        guard sessionStarted, !text.isEmpty else { return }
        // 服务端可能还在念它自己那版回答；先压住声音，等我们这句的 TTS 开始
        commandMode = true
        awaitingSayHello = true
        suppressAudio = true
        sentenceAudio.removeAll()
        replyText = text
        phase = .thinking

        // 事件 300（SayHello）可以带任意文本，让服务端用同一个音色念出来，
        // 并且会打断它正在念的那一段；事件 500 在会话空闲时实测不会触发 TTS。
        let payload: [String: Any] = ["content": text]
        if let data = try? JSONSerialization.data(withJSONObject: payload) {
            enqueue(VolcanoProtocol.encode(event: 300, payload: data, sessionID: sessionID))
        }

        sayHelloTimeout?.cancel()
        sayHelloTimeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard let self, !Task.isCancelled, self.awaitingSayHello else { return }
            self.awaitingSayHello = false
            self.commandMode = false
            self.suppressAudio = false
            if self.phase == .thinking { self.phase = .listening }
        }
    }

    private func sendStartSession() {
        let config: [String: Any] = [
            "asr": [
                "audio_info": [
                    "format": "pcm",
                    "sample_rate": 16000,
                    "channel": 1
                ],
                "extra": [
                    "end_smooth_window_ms": 1500,
                    "enable_custom_vad": false,
                    "enable_asr_twopass": false
                ]
            ],
            "dialog": [
                "bot_name": "鲸鱼",
                "system_role": """
                你是「鲸鱼」，一个自然、简短的中文语音助手。像朋友打电话一样聊天，一次只说一两句，不要复述用户的话，不要列清单，不要念来源，不要用 Markdown。普通聊天直接回答。你没有工具权限：不能真正设置闹钟、记待办、写日记或创建定时任务，也拿不到实时天气、股价和新闻；遇到这类请求，只简短说明需要 App 处理，绝对不要声称已经完成，也不要编造数据。拿不准就说拿不准。
                """,
                "speaking_style": "自然、简短、口语化",
                "dialog_id": "",
                "extra": [
                    "model": "1.2.1.1",
                    "input_mod": "keep_alive",
                    "enable_volc_websearch": false,
                    "enable_music": false,
                    "enable_loudness_norm": false,
                    "enable_conversation_truncate": false,
                    "enable_user_query_exit": false
                ]
            ],
            "tts": [
                "speaker": "zh_female_vv_jupiter_bigtts",
                "audio_config": [
                    "channel": 1,
                    "format": "pcm_s16le",
                    "sample_rate": 24000
                ],
                "extra": [
                    "tts_2.0_model": ""
                ]
            ]
        ]

        guard let payload = try? JSONSerialization.data(withJSONObject: config) else {
            fail("实时语音配置生成失败")
            return
        }
        enqueue(VolcanoProtocol.encode(event: 100, payload: payload, sessionID: sessionID))
    }

    private func flushSentenceAudio() {
        guard !sentenceAudio.isEmpty else { return }
        audio.enqueue(sentenceAudio)
        sentenceAudio.removeAll(keepingCapacity: true)
    }

    private func handlePlaybackIdle() {
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self, !Task.isCancelled, !self.audio.isPlaying else { return }
            if case .speaking = self.phase {
                self.phase = .listening
            }
            if self.mode == .readAloud {
                self.onReadAloudFinished?()
            }
        }
    }

    private func reset() {
        UIApplication.shared.isIdleTimerDisabled = true
        commandTask?.cancel()
        commandTask = nil
        commandMode = false
        awaitingSayHello = false
        userInterrupted = false
        lastUtterance = ""
        lastWasCommand = false
        dictationFinished = false
        recentTurns.removeAll()
        pendingTurnUser = ""
        interruptTimeout?.cancel()
        interruptTimeout = nil
        sayHelloTimeout?.cancel()
        sayHelloTimeout = nil
        sessionID = UUID().uuidString
        sessionStarted = false
        suppressAudio = false
        sentenceAudio.removeAll()
        transcript = ""
        replyText = ""
        errorMessage = nil
        level = 0
        pitch = 0.5
        isMuted = false
    }

    private func requestMicrophone() async -> Bool {
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        default:
            return await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    private func startCaptureWithRetry() async {
        switch phase {
        case .ended, .failed:
            return
        default:
            break
        }

        do {
            try audio.startCapture()
            return
        } catch {
            // 路由/蓝牙刚切换时输入格式可能还没稳定，250ms 后再试一次
            try? await Task.sleep(nanoseconds: 250_000_000)
        }

        switch phase {
        case .ended, .failed:
            return
        default:
            break
        }

        do {
            try audio.startCapture()
        } catch {
            fail("麦克风启动失败：\(FriendlyError.text(error))")
        }
    }

    private func fail(_ message: String) {
        UIApplication.shared.isIdleTimerDisabled = false
        commandTask?.cancel()
        commandTask = nil
        commandMode = false
        awaitingSayHello = false
        userInterrupted = false
        interruptTimeout?.cancel()
        interruptTimeout = nil
        sayHelloTimeout?.cancel()
        sayHelloTimeout = nil
        errorMessage = message
        phase = .failed(message)
        connectTimeout?.cancel()
        connectTimeout = nil
        receiveTask?.cancel()
        receiveTask = nil
        idleTask?.cancel()
        idleTask = nil
        sentenceAudio.removeAll()
        sendContinuation?.finish()
        sendContinuation = nil
        sendTask?.cancel()
        sendTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        audio.stop()
    }
}
