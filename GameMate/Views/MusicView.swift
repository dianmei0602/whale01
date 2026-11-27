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
    @Environment(\.dismiss) private var dismiss

    @State private var library = MusicLibraryService()
    @State private var imports = ImportedMusicStore()
    @State private var mode: Mode = .library
    @State private var showImporter = false
    @State private var searchText = ""
    @State private var playStartedAt = Date()
    @State private var angleAtPause: Double = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    if player.source != .none {
                        nowPlayingCard
                    }

                    SegmentedBar(items: Mode.allCases, title: { $0.rawValue }, selection: $mode)

                    switch mode {
                    case .library:
                        libraryContent
                    case .files:
                        filesContent
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .navigationTitle("音乐")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .task {
                if library.isAuthorized && library.songs.isEmpty {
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
        VStack(spacing: Space.m) {
            spinningVinyl

            HStack(spacing: Space.m) {
                Image(systemName: player.isPlaying ? "waveform" : "pause.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accentAlt)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accentAlt.opacity(0.15)))

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.title.isEmpty ? "未在播放" : player.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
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
                        .foregroundStyle(Theme.textPrimary)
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
                        .foregroundStyle(Theme.textPrimary)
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

    // MARK: - 黑胶

    private var spinningVinyl: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !player.isPlaying)) { context in
            let angle = angleAtPause
                + (player.isPlaying ? context.date.timeIntervalSince(playStartedAt) * 18 : 0)
            vinylDisc
                .rotationEffect(.degrees(angle))
        }
        .frame(width: 210, height: 210)
        .padding(.top, Space.s)
        .onChange(of: player.isPlaying) { _, playing in
            if playing {
                playStartedAt = Date()
            } else {
                let moved = angleAtPause + Date().timeIntervalSince(playStartedAt) * 18
                angleAtPause = moved.truncatingRemainder(dividingBy: 360)
            }
        }
        .onChange(of: player.title) { _, _ in
            angleAtPause = 0
            playStartedAt = Date()
        }
    }

    private var vinylDisc: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.045, green: 0.045, blue: 0.055))

            ForEach(1..<5) { ring in
                Circle()
                    .strokeBorder(Color.white.opacity(0.05), lineWidth: 1.5)
                    .padding(CGFloat(ring) * 13)
            }

            vinylCover
                .frame(width: 108, height: 108)
                .clipShape(Circle())

            Circle()
                .fill(Color(red: 0.045, green: 0.045, blue: 0.055))
                .frame(width: 14, height: 14)
        }
        .overlay(
            Circle().strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var vinylCover: some View {
        if let image = player.artwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Theme.gradient
                Image(systemName: "music.note")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    // MARK: - 音乐资料库

    @ViewBuilder
    private var libraryContent: some View {
        if library.isAuthorized {
            if !library.songs.isEmpty {
                TextField("搜索歌曲或歌手", text: $searchText)
                    .font(.footnote)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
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
                let songs = filteredSongs
                GroupCard {
                    ForEach(Array(songs.enumerated()), id: \.element.persistentID) { index, item in
                        GroupRow(showDivider: index < songs.count - 1) {
                            Button {
                                player.playLibrary(songs, startIndex: index)
                            } label: {
                                libraryRow(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        } else {
            VStack(spacing: Space.m) {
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
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.s)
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
            .padding(.vertical, Space.xl)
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
        HStack(spacing: Space.m) {
            artworkView(item)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title ?? "未知歌曲")
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(item.artist ?? "未知艺人")
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: Space.xs)
            Text(timeString(item.playbackDuration))
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
        }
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
        VStack(alignment: .leading, spacing: Space.m) {
            Button {
                showImporter = true
            } label: {
                HStack(spacing: Space.s) {
                    Image(systemName: "square.and.arrow.down")
                    Text("从「文件」导入音频")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
                .font(.gmSection)
                .foregroundStyle(Theme.textPrimary)
                .card(padding: Space.m)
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
                let tracks = imports.tracks
                GroupCard {
                    ForEach(Array(tracks.enumerated()), id: \.element) { index, url in
                        GroupRow(showDivider: index < tracks.count - 1) {
                            Button {
                                player.playFiles(tracks, startIndex: index)
                            } label: {
                                fileRow(url)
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
        }
    }

    private func fileRow(_ url: URL) -> some View {
        HStack(spacing: Space.m) {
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
                    .font(.gmBody.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(ImportedMusicStore.fileSize(url))
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
            }
            Spacer(minLength: Space.xs)
            Image(systemName: "play.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Theme.accentAlt)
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