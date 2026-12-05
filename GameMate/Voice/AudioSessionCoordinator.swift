import Foundation
import AVFoundation

struct AudioSessionDriver {
    var setCategory: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions) throws -> Void
    var setActive: (Bool, AVAudioSession.SetActiveOptions) throws -> Void
    var overrideSpeaker: () throws -> Void
    var outputUsesBuiltInReceiver: () -> Bool

    static let live = AudioSessionDriver(
        setCategory: { category, mode, options in
            try AVAudioSession.sharedInstance().setCategory(category, mode: mode, options: options)
        },
        setActive: { active, options in
            try AVAudioSession.sharedInstance().setActive(active, options: options)
        },
        overrideSpeaker: {
            try AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
        },
        outputUsesBuiltInReceiver: {
            AVAudioSession.sharedInstance().currentRoute.outputs.contains {
                $0.portType == .builtInReceiver
            }
        }
    )
}

@MainActor
final class AudioSessionCoordinator {
    static let shared = AudioSessionCoordinator()

    var onInterruption: ((AudioInterruption) -> Void)?
    var onRouteChange: ((AudioRouteChange) -> Void)?

    private let driver: AudioSessionDriver
    private let notificationCenter: NotificationCenter
    private var observers: [NSObjectProtocol] = []
    private var voiceUsers = 0

    init(
        driver: AudioSessionDriver = .live,
        notificationCenter: NotificationCenter = .default
    ) {
        self.driver = driver
        self.notificationCenter = notificationCenter
    }

    func activateVoice() throws {
        if voiceUsers == 0 {
            try configureVoice()
            startObservers()
        }
        voiceUsers += 1
    }

    func deactivateVoice() {
        guard voiceUsers > 0 else { return }
        voiceUsers -= 1
        guard voiceUsers == 0 else { return }
        stopObservers()
        try? driver.setActive(false, .notifyOthersOnDeactivation)
    }

    func activatePlayback() {
        guard voiceUsers == 0 else { return }
        try? driver.setCategory(.playback, .default, [])
        try? driver.setActive(true, [])
    }

    func preparePlayback() {
        guard voiceUsers == 0 else { return }
        try? driver.setCategory(.playback, .default, [])
    }

    func reactivateVoice() {
        guard voiceUsers > 0 else { return }
        try? configureVoice()
    }

    private func configureVoice() throws {
        try driver.setCategory(
            .playAndRecord,
            .default,
            [.defaultToSpeaker, .allowBluetooth]
        )
        try driver.setActive(true, [])
        if driver.outputUsesBuiltInReceiver() {
            try? driver.overrideSpeaker()
        }
    }

    private func startObservers() {
        guard observers.isEmpty else { return }
        observers.append(notificationCenter.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            Task { @MainActor in self?.handleInterruption(note) }
        })
        observers.append(notificationCenter.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            Task { @MainActor in self?.handleRouteChange(note) }
        })
    }

    private func stopObservers() {
        for observer in observers {
            notificationCenter.removeObserver(observer)
        }
        observers.removeAll()
    }

    private func handleInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else {
            return
        }

        switch type {
        case .began:
            onInterruption?(.began)
        case .ended:
            let optionsRaw = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            let shouldResume = options.contains(.shouldResume)
            if shouldResume {
                reactivateVoice()
            }
            onInterruption?(.ended(shouldResume: shouldResume))
        @unknown default:
            onInterruption?(.began)
        }
    }

    private func handleRouteChange(_ note: Notification) {
        guard voiceUsers > 0,
              let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else {
            return
        }

        switch reason {
        case .oldDeviceUnavailable:
            try? driver.overrideSpeaker()
            reactivateVoice()
            onRouteChange?(.oldDeviceUnavailable)
        case .newDeviceAvailable:
            reactivateVoice()
            onRouteChange?(.newDeviceAvailable)
        default:
            onRouteChange?(.other)
        }
    }
}
