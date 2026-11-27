import SwiftUI
import MediaPlayer
import UniformTypeIdentifiers

struct MusicView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case albums = "专辑"
        case files = "导入文件"

        var id: String { rawValue }
    }

    @Environment(AudioPlayerService.self) private var player
    @Environment(\.dismiss) private var dismiss

    @State private var library = MusicLibraryService()
    @State private var imports = ImportedMusicStore()
    @State private var mode: Mode = .albums
    @State private var showImporter = false
    @State private var searchText = ""
    @State private var playStartedAt = Date()
    @State private var angleAtPause: Double = 0

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    nowPlaying
                    SegmentedBar(items: Mode.allCases, title: { $0.rawValue }, selection: $mode)

                    switch mode {
                    case .albums:
                        albumsContent
                    case .files:
                        filesContent
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnTap()
            .background(AppBackground())
            .navigationTitle("音乐")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .task {
                if library.isAuthorized && library.albums.isEmpty {
                    library.loadAlbums()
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

    private var nowPlaying: some View {
        VStack(spacing: Space.m) {
            spinningVinyl

            VStack(spacing: 2) {
                Text(player.title.isEmpty ? "还没开始播放" : player.title)
                    .font(.gmTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(player.subtitle.isEmpty ? "选一张专辑，或者导入音频" : player.subtitle)
                    .font(.gmMeta)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }

            HStack(spacing: Space.xl) {
                controlButton(icon: "backward.fill", size: 20) {
                    player.previous()
                }
                .disabled(player.source == .none)

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 62, height: 62)
                        .background(Circle().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(player.source == .none)
                .opacity(player.source == .none ? 0.4 : 1)

                controlButton(icon: "forward.fill", size: 20) {
                    player.next()
                }
                .disabled(player.source == .none)
            }

            if player.duration > 0 {
                VStack(spacing: 2) {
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
                    .font(.gmMeta)
                    .foregroundStyle(Theme.tertiaryText)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s)
    }

    private func controlButton(icon: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 黑胶

    private var spinningVinyl: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !player.isPlaying)) { context in
            let angle = angleAtPause
                + (player.isPlaying ? context.date.timeIntervalSince(playStartedAt) * 18 : 0)
            vinylDisc
                .rotationEffect(.degrees(angle))
        }
        .frame(width: 230, height: 230)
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
                    .padding(CGFloat(ring) * 15)
            }

            vinylCover
                .frame(width: 118, height: 118)
                .clipShape(Circle())

            Circle()
                .fill(Color(red: 0.045, green: 0.045, blue: 0.055))
                .frame(width: 15, height: 15)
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
                    .font(.system(size: 32))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    // MARK: - 专辑

    @ViewBuilder
    private var albumsContent: some View {
        if library.isAuthorized {
            if !library.albums.isEmpty {
                TextField("搜索专辑或歌手", text: $searchText)
                    .font(.gmBody)
                    .autocorrectionDisabled()
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.cardHigh)
                    )
            }

            if filteredAlbums.isEmpty {
                EmptyStateView(
                    icon: "square.stack",
                    title: "没有可播放的专辑",
                    message: library.errorMessage ?? "手机里还没有下载到「音乐」App 的专辑"
                )
                .card()
            } else {
                LazyVGrid(columns: columns, spacing: Space.l) {
                    ForEach(filteredAlbums) { album in
                        Button {
                            play(album)
                        } label: {
                            albumCell(album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else {
            VStack(spacing: Space.m) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.tertiaryText)
                Text("允许访问音乐资料库后，就能直接播放手机里已下载的专辑")
                    .font(.gmBody)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                Button {
                    Task { await library.requestAccess() }
                } label: {
                    Text("授权访问")
                        .font(.gmSection)
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.s)
                        .background(Capsule().fill(Theme.accent))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                if let message = library.errorMessage {
                    Text(message)
                        .font(.gmMeta)
                        .foregroundStyle(Theme.tertiaryText)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.xl)
            .card()
        }
    }

    private func albumCell(_ album: MusicLibraryService.Album) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            albumArtwork(album)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(album.title)
                .font(.gmBody.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Text("\(album.artist) · \(album.count) 首")
                .font(.gmMeta)
                .foregroundStyle(Theme.tertiaryText)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func albumArtwork(_ album: MusicLibraryService.Album) -> some View {
        if let image = album.artwork?.image(at: CGSize(width: 400, height: 400)) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Theme.gradient
                Image(systemName: "opticaldisc")
                    .font(.system(size: 34))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var filteredAlbums: [MusicLibraryService.Album] {
        guard !searchText.isEmpty else { return library.albums }
        return library.albums.filter { album in
            album.title.localizedCaseInsensitiveContains(searchText)
                || album.artist.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func play(_ album: MusicLibraryService.Album) {
        player.playLibrary(album.items, startIndex: 0)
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