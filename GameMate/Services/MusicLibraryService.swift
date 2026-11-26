import Foundation
import MediaPlayer
import Observation

@MainActor
@Observable
final class MusicLibraryService {
    var status: MPMediaLibraryAuthorizationStatus = MPMediaLibrary.authorizationStatus()
    var songs: [MPMediaItem] = []
    var isLoading = false
    var errorMessage: String?

    var isAuthorized: Bool { status == .authorized }

    func requestAccess() async {
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<MPMediaLibraryAuthorizationStatus, Never>) in
            MPMediaLibrary.requestAuthorization { newStatus in
                continuation.resume(returning: newStatus)
            }
        }
        status = result
        switch result {
        case .authorized:
            loadSongs()
        case .denied, .restricted:
            errorMessage = "没有音乐资料库权限，可到「设置 › 隐私 › 媒体与 Apple Music」中开启"
        default:
            break
        }
    }

    func loadSongs() {
        guard status == .authorized else { return }
        isLoading = true
        defer { isLoading = false }
        let query = MPMediaQuery.songs()
        query.groupingType = .title
        let all = query.items ?? []
        songs = all.filter { !$0.isCloudItem }
        if songs.isEmpty {
            errorMessage = "音乐资料库里还没有已下载的歌曲"
        }
    }
}