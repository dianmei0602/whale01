import Foundation
import AVFoundation

// MARK: - 音频

@MainActor
final class VolcanoAudioIO {
    private let engine = AVAudioEngine()
    private let pcmPlayer = VolcanoPCMPlayer()
    private var capture: VolcanoAudioCapture?
    private var prepared = false
    private var capturing = false

    var onChunk: ((Data) -> Void)?
    var onLevel: ((Double) -> Void)?
    var onPitch: ((Double) -> Void)?
    var onPlaybackIdle: (() -> Void)?

    var isPlaying: Bool { pcmPlayer.isPlaying }

    func prepare() throws {
        guard !prepared else { return }
        pcmPlayer.onIdle = { [weak self] in self?.onPlaybackIdle?() }
        prepared = true
    }

    func startCapture() throws {
        guard prepared, !capturing else { return }
        let input = engine.inputNode
        var inputFormat = input.inputFormat(forBus: 0)

        if inputFormat.sampleRate <= 0 || inputFormat.channelCount == 0 {
            AudioSessionCoordinator.shared.reactivateVoice()
            inputFormat = input.inputFormat(forBus: 0)
        }

        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw VolcanoAudioError.badInputFormat
        }

        let outputFormat = AVAudioFormat(
            standardFormatWithSampleRate: 16000,
            channels: 1
        )!
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            throw VolcanoAudioError.converterUnavailable
        }

        let capture = VolcanoAudioCapture(
            converter: converter,
            outputFormat: outputFormat,
            onChunk: { [weak self] data in
                Task { @MainActor in self?.onChunk?(data) }
            },
            onLevel: { [weak self] value in
                Task { @MainActor in self?.onLevel?(value) }
            },
            onPitch: { [weak self] value in
                Task { @MainActor in self?.onPitch?(value) }
            }
        )
        self.capture = capture

        if engine.isRunning {
            engine.stop()
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { buffer, _ in
            capture.process(buffer)
        }

        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            self.capture = nil
            throw error
        }
        capturing = true
    }

    func enqueue(_ pcm: Data) {
        pcmPlayer.enqueue(pcm)
    }

    func stopPlayback() {
        pcmPlayer.stop()
    }

    func pausePlayback() {
        pcmPlayer.pause()
    }

    func resumePlayback() {
        pcmPlayer.resume()
    }

    func suspendCapture() {
        if capturing {
            engine.inputNode.removeTap(onBus: 0)
            capturing = false
        }
        capture = nil
        if engine.isRunning {
            engine.stop()
        }
        prepared = false
    }

    func stop() {
        suspendCapture()
        pcmPlayer.stop()
        prepared = false
    }
}

/// 把服务端 24k s16le PCM 加上 WAV 头，用 AVAudioPlayer 顺序播放。
@MainActor
private final class VolcanoPCMPlayer: NSObject, AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?
    private var queue: [Data] = []
    private var manuallyPaused = false
    var onIdle: (() -> Void)?

    var isPlaying: Bool { player != nil || !queue.isEmpty }

    func enqueue(_ pcm: Data) {
        guard !pcm.isEmpty else { return }
        queue.append(pcm)
        playNextIfIdle()
    }

    func stop() {
        queue.removeAll()
        player?.stop()
        player = nil
        manuallyPaused = false
    }

    func pause() {
        manuallyPaused = true
        player?.pause()
    }

    func resume() {
        manuallyPaused = false
        player?.play()
    }

    private func playNextIfIdle() {
        guard player == nil, !queue.isEmpty else { return }
        let pcm = queue.removeFirst()
        guard let wav = Self.wavData(pcm),
              let player = try? AVAudioPlayer(data: wav) else {
            playNextIfIdle()
            return
        }
        player.delegate = self
        player.volume = 1.0
        self.player = player
        player.play()
        if manuallyPaused {
            player.pause()
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.player = nil
            self.playNextIfIdle()
            if self.player == nil && self.queue.isEmpty {
                self.onIdle?()
            }
        }
    }

    private static func wavData(_ pcm: Data) -> Data? {
        guard pcm.count >= 2 else { return nil }
        let sampleRate: UInt32 = 24000
        let channels: UInt16 = 1
        let bits: UInt16 = 16
        let dataSize = UInt32(pcm.count)
        let byteRate = sampleRate * UInt32(channels) * UInt32(bits / 8)
        let blockAlign = channels * (bits / 8)

        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        appendLE(36 + dataSize, to: &data)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendLE(UInt32(16), to: &data)
        appendLE(UInt16(1), to: &data)
        appendLE(channels, to: &data)
        appendLE(sampleRate, to: &data)
        appendLE(byteRate, to: &data)
        appendLE(blockAlign, to: &data)
        appendLE(bits, to: &data)
        data.append(contentsOf: Array("data".utf8))
        appendLE(dataSize, to: &data)
        data.append(pcm)
        return data
    }

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }
}

enum VolcanoAudioError: LocalizedError {
    case badInputFormat
    case converterUnavailable

    var errorDescription: String? {
        switch self {
        case .badInputFormat: return "麦克风输入格式不可用"
        case .converterUnavailable: return "音频转换器初始化失败"
        }
    }
}

enum VolcanoTestError: LocalizedError {
    case timeout

    var errorDescription: String? { "连接超时" }
}

/// 输入 tap 在音频线程回调，只做格式转换和切片；
/// 切片通过闭包交给主线程发 WebSocket。
private final class VolcanoAudioCapture: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat
    private let onChunk: (Data) -> Void
    private let onLevel: (Double) -> Void
    private let onPitch: (Double) -> Void

    private var remainder = Data()
    private var lastLevelAt = Date.distantPast
    private var lastPitchAt = Date.distantPast
    private var smoothedPitch: Double = 0.5

    init(
        converter: AVAudioConverter,
        outputFormat: AVAudioFormat,
        onChunk: @escaping (Data) -> Void,
        onLevel: @escaping (Double) -> Void,
        onPitch: @escaping (Double) -> Void
    ) {
        self.converter = converter
        self.outputFormat = outputFormat
        self.onChunk = onChunk
        self.onLevel = onLevel
        self.onPitch = onPitch
    }

    func process(_ buffer: AVAudioPCMBuffer) {
        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else {
            return
        }

        var error: NSError?
        var supplied = false
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if supplied {
                outStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return buffer
        }

        let produced: Bool
        switch status {
        case .haveData, .inputRanDry:
            produced = true
        default:
            produced = false
        }

        if produced,
           output.frameLength > 0,
           let channel = output.floatChannelData?[0] {
            let frames = Int(output.frameLength)
            var samples = [Int16](repeating: 0, count: frames)
            for index in 0..<frames {
                let value = max(-1, min(1, channel[index]))
                samples[index] = Int16(value * 32_767)
            }
            samples.withUnsafeBufferPointer { buffer in
                remainder.append(Data(buffer: buffer))
            }
            while remainder.count >= 640 {
                onChunk(Data(remainder.prefix(640)))
                remainder.removeFirst(640)
            }
        }

        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for index in 0..<count {
            let sample = channel[index]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(count))
        let normalized = min(1, Double(rms) * 9)

        let now = Date()
        if now.timeIntervalSince(lastLevelAt) >= 0.05 {
            lastLevelAt = now
            onLevel(normalized)
        }

        // 用零交叉率粗略估基频，映射到 70–400Hz 的 0…1 区间
        guard rms > 0.008, buffer.format.sampleRate > 0 else { return }
        var crossings = 0
        var previousPositive = channel[0] >= 0
        for index in 1..<count {
            let positive = channel[index] >= 0
            if positive != previousPositive { crossings += 1 }
            previousPositive = positive
        }
        let duration = Double(count) / buffer.format.sampleRate
        guard duration > 0 else { return }
        let frequency = Double(crossings) / 2.0 / duration
        let clamped = min(400, max(70, frequency))
        let normalizedPitch = log(clamped / 70) / log(400 / 70)

        if now.timeIntervalSince(lastPitchAt) >= 0.10 {
            lastPitchAt = now
            smoothedPitch += (normalizedPitch - smoothedPitch) * 0.22
            onPitch(smoothedPitch)
        }
    }
}
