import Foundation
import AVFoundation

enum AudioSession {
    /// 语音通话期间保持 playAndRecord；普通播放才切到 playback。
    @MainActor
    static func activatePlayback() {
        AudioSessionCoordinator.shared.activatePlayback()
    }

    @MainActor
    static func preparePlayback() {
        AudioSessionCoordinator.shared.preparePlayback()
    }
}
