import Foundation

enum VoiceFailure: Error, Equatable, Sendable {
    case configurationMissing
    case microphoneDenied
    case audioUnavailable(String)
    case transport(String)

    var message: String {
        switch self {
        case .configurationMissing:
            return "还没有配置实时语音凭证"
        case .microphoneDenied:
            return "没有麦克风权限，请到系统设置里开启"
        case .audioUnavailable(let text), .transport(let text):
            return text
        }
    }
}

enum VoiceSessionState: Equatable, Sendable {
    case idle
    case connecting
    case listening
    case thinking
    case speaking
    case reconnecting
    case ended
    case failed(VoiceFailure)

    var isTerminal: Bool {
        switch self {
        case .ended, .failed:
            return true
        default:
            return false
        }
    }

    var isActive: Bool {
        switch self {
        case .connecting, .listening, .thinking, .speaking, .reconnecting:
            return true
        default:
            return false
        }
    }
}

enum VoiceEvent: Equatable, Sendable {
    case state(VoiceSessionState)
    case transcript(String)
    case reply(String)
    case level(Double)
    case pitch(Double)
    case retryAvailability(Bool)
    case muted(Bool)
}

enum AudioInterruption: Equatable, Sendable {
    case began
    case ended(shouldResume: Bool)
}

enum AudioRouteChange: Equatable, Sendable {
    case oldDeviceUnavailable
    case newDeviceAvailable
    case other
}
