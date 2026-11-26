import SwiftUI
import MediaPlayer
import UniformTypeIdentifiers

struct MusicView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case library = "手机音乐"
        case files = "导入文件"

        var id: String { rawValue }
    }

    @Environment(AudioPlayerService.self) private var player

    @State private var library = MusicLibraryService()
    @State private var imports = ImportedMusicStore()
    @State private var mode: Mode = .library
    @State private var showImporter = false
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if player.source != .none {
                        nowPlayingCard
                    }

                    Picker("来源", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch mode {
                    case .library:
                        libraryContent
                    case .files:
                        filesContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("音乐")
            .navigationBarTitleDisplayMode(.large)
            .task {
                if library.status == .notDetermined {
                    await library.requestAccess()
                } else if library.isAuthorized && library.songs.isEmpty {
                    library.loadSongs()
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    imports.importFiles(urls)
                }
            }
            .alert("导入", isPresented: importAlertBinding) {
                Button("好", role: .cancel) {}
            } message: {
                Text(imports.errorMessage ?? "")
            }
        }
    }

    // MARK: - 正在播放

    private var nowPlayingCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: player.isPlaying ? "waveform" : "pause.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accentAlt)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accentAlt.opacity(0.15)))

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.title.isEmpty ? "未在播放" : player.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(player.subtitle)
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    player.previous()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.accent))
                }
                .buttonStyle(.plain)

                Button {
                    player.next()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }

            Slider(
                value: Binding(
                    get: { player.currentTime },
                    set: { player.seek(to: $0) }
                ),
                in: 0...max(player.duration, 0.01)
            )
            .tint(Theme.accentAlt)

            HStack {
                Text(timeString(player.currentTime))
                Spacer()
                Text(timeString(player.duration))
            }
            .font(.caption2)
            .foregroundStyle(Theme.tertiaryText)
        }
        .card()
    }

    // MARK: - 音乐资料库

    @ViewBuilder
    private var libraryContent: some View {
        if library.isAuthorized {
            if !library.songs.isEmpty {
                TextField("搜索歌曲或歌手", text: $searchText)
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.cardHigh))
                    .autocorrectionDisabled()

                Text("共 \(library.songs.count) 首已下载歌曲")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if filteredSongs.isEmpty {
                EmptyStateView(
                    icon: "music.note.list",
                    title: "没有可播放的歌曲",
                    message: library.errorMessage ?? "手机里还没有下载到「音乐」App 的歌曲"
                )
                .card()
            } else {
                ForEach(Array(filteredSongs.enumerated()), id: \.element.persistentID) { index, item in
                    Button {
                        player.playLibrary(filteredSongs, startIndex: index)
                    } label: {
                        libraryRow(item)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.tertiaryText)
                Text("允许访问音乐资料库后，就能直接播放手机里已下载的歌曲")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                Button {
                    Task { await library.requestAccess() }
                } label: {
                    Text("授权访问")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Theme.accent))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                if let message = library.errorMessage {
                    Text(message)
                        .font(.caption2)
                        .foregroundStyle(Theme.tertiaryText)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .card()
        }
    }

    private var filteredSongs: [MPMediaItem] {
        guard !searchText.isEmpty else { return library.songs }
        return library.songs.filter { item in
            (item.title ?? "").localizedCaseInsensitiveContains(searchText)
                || (item.artist ?? "").localizedCaseInsensitiveContains(searchText)
                || (item.albumTitle ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    private func libraryRow(_ item: MPMediaItem) -> some View {
        HStack(spacing: 12) {
            artworkView(item)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title ?? "未知歌曲")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(item.artist ?? "未知艺人")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(timeString(item.playbackDuration))
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
        .card(padding: 10)
    }

    @ViewBuilder
    private func artworkView(_ item: MPMediaItem) -> some View {
        if let artwork = item.artwork, let image = artwork.image(at: CGSize(width: 88, height: 88)) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        } else {
            ZStack {
                Theme.cardHigh
                Image(systemName: "music.note")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
    }

    // MARK: - 导入的文件

    private var filesContent: some View {
        VStack(spacing: 12) {
            Button {
                showImporter = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.down")
                    Text("从「文件」导入音频")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryText)
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
                .card(padding: 14)
            }
            .buttonStyle(.plain)

            if imports.tracks.isEmpty {
                EmptyStateView(
                    icon: "folder",
                    title: "还没有导入音频",
                    message: "支持 mp3 / m4a / flac / wav 等格式，导入后存在 App 内部"
                )
                .card()
            } else {
                ForEach(Array(imports.tracks.enumerated()), id: \.element) { index, url in
                    Button {
                        player.playFiles(imports.tracks, startIndex: index)
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Theme.cardHigh
                                Image(systemName: "waveform")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Theme.accentAlt)
                            }
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(ImportedMusicStore.displayName(url))
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(ImportedMusicStore.fileSize(url))
                                    .font(.caption2)
                                    .foregroundStyle(Theme.tertiaryText)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(Theme.accentAlt)
                        }
                        .card(padding: 10)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("删除", role: .destructive) {
                            imports.delete(url)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 工具

    private var importAlertBinding: Binding<Bool> {
        Binding(
            get: { imports.errorMessage != nil },
            set: { newValue in
                if !newValue { imports.errorMessage = nil }
            }
        )
    }

    private func timeString(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}