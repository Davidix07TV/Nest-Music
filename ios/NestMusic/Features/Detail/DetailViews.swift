//
//  DetailViews.swift
//  Nest Music
//
//  Album, artist, online playlist and local playlist detail screens.
//

import Foundation
import SwiftUI

// MARK: - Shared header

struct DetailHero<Actions: View>: View {
    let title: String
    let subtitle: String?
    let meta: String?
    let descriptionText: String?
    let thumbnail: String?
    var isCircle: Bool = false
    var placeholderIcon: String = "music.note"
    let actions: () -> Actions

    @Environment(\.nestColors) private var colors

    init(
        title: String,
        subtitle: String? = nil,
        meta: String? = nil,
        descriptionText: String? = nil,
        thumbnail: String?,
        isCircle: Bool = false,
        placeholderIcon: String = "music.note",
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.subtitle = subtitle
        self.meta = meta
        self.descriptionText = descriptionText
        self.thumbnail = thumbnail
        self.isCircle = isCircle
        self.placeholderIcon = placeholderIcon
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: 12) {
            ArtworkView(
                url: thumbnail,
                cornerRadius: isCircle ? 82 : 22,
                maxDimension: 700,
                placeholderIcon: isCircle ? "person.fill" : placeholderIcon
            )
            .frame(width: 184, height: 184)
            .shadow(color: Color.black.opacity(0.28), radius: 20, x: 0, y: 10)

            Text(title)
                .font(.title2.weight(.bold))
                .foregroundColor(colors.onSurface)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, NestMetrics.gutter)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(colors.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, NestMetrics.gutter)
            }

            if let meta, !meta.isEmpty {
                Text(meta)
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, NestMetrics.gutter)
            }

            actions()

            if let descriptionText, !descriptionText.isEmpty {
                Text(descriptionText)
                    .font(.footnote)
                    .foregroundColor(colors.secondary)
                    .lineLimit(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, NestMetrics.gutter)
                    .padding(.top, 4)
            }
        }
        .padding(.top, 12)
        .frame(maxWidth: .infinity)
    }
}

private func durationLine(for songs: [Song]) -> String? {
    let seconds = songs.compactMap(\.durationSeconds).reduce(0, +)
    guard seconds > 0 else { return nil }
    let totalMinutes = Int((seconds / 60.0).rounded())
    if totalMinutes >= 60 {
        return "\(totalMinutes / 60) hr \(totalMinutes % 60) min"
    }
    return "\(totalMinutes) min"
}

private func metaLine(year: Int?, songs: [Song]) -> String {
    var parts: [String] = []
    if let year { parts.append(String(year)) }
    let count = songs.count
    parts.append("\(count) song\(count == 1 ? "" : "s")")
    if let duration = durationLine(for: songs) {
        parts.append(duration)
    }
    return parts.joined(separator: " • ")
}

private struct SaveCollectionButton: View {
    let title: String
    var savedTitle: String = "Saved"
    let saved: Bool
    let action: () -> Void

    @Environment(\.nestColors) private var colors

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .font(.subheadline.weight(.semibold))
                Text(saved ? savedTitle : title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundColor(saved ? colors.primary : colors.onSurface)
            .frame(width: 58, height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colors.surfaceContainerHigh)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Album

struct AlbumDetailView: View {
    let browseId: String

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @State private var detail: AlbumDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            if let detail {
                albumContent(detail)
            } else if isLoading {
                LoadingView(label: "Loading album…")
                    .padding(.top, 60)
            } else {
                MessageView(
                    icon: "square.stack",
                    title: "Could not load album",
                    message: errorMessage,
                    retryTitle: "Try again"
                ) {
                    Task { await load() }
                }
                .padding(.top, 40)
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle(detail?.album.title ?? "Album")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: browseId) { await load() }
    }

    @MainActor
    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            detail = try await InnerTubeClient.shared.albumDetail(browseId: browseId)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func albumContent(_ detail: AlbumDetail) -> some View {
        let saved = library.isAlbumSaved(detail.album.browseId)
        return VStack(alignment: .leading, spacing: 16) {
            DetailHero(
                title: detail.album.title,
                subtitle: detail.artists.map(\.name).joined(separator: ", ").nilIfEmpty ?? detail.album.artist,
                meta: metaLine(year: detail.album.year, songs: detail.songs),
                descriptionText: detail.descriptionText,
                thumbnail: detail.album.thumbnail,
                placeholderIcon: "square.stack"
            ) {
                PlayShuffleRow(
                    canPlay: !detail.songs.isEmpty,
                    onPlay: {
                        engine.play(songs: detail.songs, startingAt: 0, title: detail.album.title)
                    },
                    onShuffle: {
                        engine.shufflePlay(songs: detail.songs, title: detail.album.title)
                    }
                ) {
                    SaveCollectionButton(title: "Save", saved: saved) {
                        library.toggleAlbum(detail.album, artists: detail.artists)
                    }
                }
                .padding(.horizontal, NestMetrics.gutter)
            }

            if detail.songs.isEmpty {
                MessageView(
                    icon: "music.note",
                    title: "No tracks",
                    message: "This album has no playable tracks."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(detail.songs.enumerated()), id: \.offset) { index, song in
                        Button {
                            engine.play(songs: detail.songs, startingAt: index, title: detail.album.title)
                        } label: {
                            SongRow(
                                song: song,
                                isActive: engine.currentSong?.videoId == song.videoId,
                                showIndex: index + 1
                            )
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .songActions(song)

                        if index < detail.songs.count - 1 {
                            Divider()
                                .padding(.leading, 86)
                        }
                    }
                }
            }
        }
        .padding(.bottom, 30)
    }
}

// MARK: - Artist

struct ArtistDetailView: View {
    let browseId: String

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @State private var detail: ArtistDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            if let detail {
                artistContent(detail)
            } else if isLoading {
                LoadingView(label: "Loading artist…")
                    .padding(.top, 60)
            } else {
                MessageView(
                    icon: "person.fill",
                    title: "Could not load artist",
                    message: errorMessage,
                    retryTitle: "Try again"
                ) {
                    Task { await load() }
                }
                .padding(.top, 40)
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle(detail?.artist.name ?? "Artist")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: browseId) { await load() }
    }

    @MainActor
    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            detail = try await InnerTubeClient.shared.artistDetail(browseId: browseId)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func artistContent(_ detail: ArtistDetail) -> some View {
        let saved = library.isArtistSaved(detail.artist.browseId)
        let hasAnything = !detail.topSongs.isEmpty || !detail.albums.isEmpty || !detail.singles.isEmpty
            || !detail.playlists.isEmpty || !detail.similarArtists.isEmpty
        return VStack(alignment: .leading, spacing: 22) {
            DetailHero(
                title: detail.artist.name,
                subtitle: nil,
                meta: detail.topSongs.isEmpty ? "Artist" : "Artist • \(detail.topSongs.count) top songs",
                descriptionText: detail.descriptionText,
                thumbnail: detail.artist.thumbnail,
                isCircle: true
            ) {
                PlayShuffleRow(
                    canPlay: !detail.topSongs.isEmpty,
                    onPlay: {
                        engine.play(songs: detail.topSongs, startingAt: 0, title: detail.artist.name)
                    },
                    onShuffle: {
                        engine.shufflePlay(songs: detail.topSongs, title: detail.artist.name)
                    }
                ) {
                    SaveCollectionButton(title: "Follow", savedTitle: "Following", saved: saved) {
                        library.toggleArtist(detail.artist)
                    }
                }
                .padding(.horizontal, NestMetrics.gutter)
            }

            if !detail.topSongs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Top songs")
                        .font(.title3.weight(.bold))
                        .foregroundColor(colors.onSurface)
                        .padding(.horizontal, NestMetrics.gutter)

                    ForEach(Array(detail.topSongs.prefix(10).enumerated()), id: \.offset) { index, song in
                        Button {
                            engine.play(songs: detail.topSongs, startingAt: index, title: detail.artist.name)
                        } label: {
                            SongRow(
                                song: song,
                                isActive: engine.currentSong?.videoId == song.videoId,
                                showIndex: index + 1
                            )
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                        .songActions(song)
                    }
                }
            }

            itemShelf("Albums", detail.albums.map(HomeItem.album))
            itemShelf("Singles & EPs", detail.singles.map(HomeItem.album))
            itemShelf("Playlists", detail.playlists.map(HomeItem.playlist))
            itemShelf("Similar artists", detail.similarArtists.map(HomeItem.artist))

            if !hasAnything {
                MessageView(
                    icon: "person.fill",
                    title: "Nothing here yet",
                    message: "This artist has no songs or releases on YouTube Music."
                )
            }
        }
        .padding(.bottom, 30)
    }

    @ViewBuilder
    private func itemShelf(_ title: String, _ items: [HomeItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(colors.onSurface)
                    .padding(.horizontal, NestMetrics.gutter)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(items) { item in
                            HomeItemTile(item: item, width: 148) { song in
                                engine.play(song)
                            }
                        }
                    }
                    .padding(.horizontal, NestMetrics.gutter)
                }
            }
        }
    }
}

// MARK: - Online playlist

struct PlaylistDetailView: View {
    let browseId: String
    let initialTitle: String
    let initialThumbnail: String?

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @State private var detail: PlaylistDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            if let detail {
                playlistContent(detail)
            } else if isLoading {
                LoadingView(label: "Loading playlist…")
                    .padding(.top, 60)
            } else {
                MessageView(
                    icon: "music.note.list",
                    title: "Could not load playlist",
                    message: errorMessage,
                    retryTitle: "Try again"
                ) {
                    Task { await load() }
                }
                .padding(.top, 40)
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle(detail?.playlist.title ?? initialTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: browseId) { await load() }
    }

    @MainActor
    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            detail = try await InnerTubeClient.shared.playlistDetail(id: browseId)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func playlistContent(_ detail: PlaylistDetail) -> some View {
        let playlist = detail.playlist
        let saved = library.isPlaylistSaved(playlist.browseId)
        return VStack(alignment: .leading, spacing: 16) {
            DetailHero(
                title: playlist.title,
                subtitle: playlist.author ?? playlist.subtitle,
                meta: "\(detail.songs.count) song\(detail.songs.count == 1 ? "" : "s")" + (durationLine(for: detail.songs).map { " • \($0)" } ?? ""),
                descriptionText: playlist.descriptionText,
                thumbnail: playlist.thumbnail ?? initialThumbnail,
                placeholderIcon: "music.note.list"
            ) {
                PlayShuffleRow(
                    canPlay: !detail.songs.isEmpty,
                    onPlay: {
                        engine.play(songs: detail.songs, startingAt: 0, title: playlist.title)
                    },
                    onShuffle: {
                        engine.shufflePlay(songs: detail.songs, title: playlist.title)
                    }
                ) {
                    SaveCollectionButton(title: "Save", saved: saved) {
                        library.toggleSavedPlaylist(playlist)
                    }
                }
                .padding(.horizontal, NestMetrics.gutter)
            }

            if detail.songs.isEmpty {
                MessageView(
                    icon: "music.note.list",
                    title: "Empty playlist",
                    message: "This playlist has no playable tracks."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(detail.songs.enumerated()), id: \.offset) { index, song in
                        Button {
                            engine.play(songs: detail.songs, startingAt: index, title: playlist.title)
                        } label: {
                            SongRow(
                                song: song,
                                isActive: engine.currentSong?.videoId == song.videoId,
                                showIndex: index + 1
                            )
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .songActions(song)

                        if index < detail.songs.count - 1 {
                            Divider()
                                .padding(.leading, 86)
                        }
                    }
                }
            }
        }
        .padding(.bottom, 30)
    }
}

// MARK: - Local playlist

struct LocalPlaylistDetailView: View {
    let playlistId: UUID

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @Environment(\.dismiss) private var dismiss

    @State private var showRename = false
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if let playlist = library.playlist(id: playlistId) {
                playlistList(playlist)
            } else {
                MessageView(
                    icon: "music.note.list",
                    title: "Playlist not found",
                    message: "It may have been deleted."
                )
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle(library.playlist(id: playlistId)?.name ?? "Playlist")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if library.playlist(id: playlistId) != nil {
                    Menu {
                        Button {
                            showRename = true
                        } label: {
                            Label("Rename playlist", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete playlist", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showRename) {
            PlaylistNameSheet(
                title: "Rename playlist",
                initialName: library.playlist(id: playlistId)?.name ?? ""
            ) { name in
                library.renamePlaylist(id: playlistId, name: name)
            }
        }
        .alert("Delete playlist?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                library.deletePlaylist(id: playlistId)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The playlist is removed from your library. Songs and downloads are kept.")
        }
    }

    private func playlistList(_ playlist: LocalPlaylist) -> some View {
        List {
            Section {
                header(playlist)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if playlist.songs.isEmpty {
                Section {
                    Text("Add songs from any song menu or detail screen.")
                        .font(.subheadline)
                        .foregroundColor(colors.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                        .listRowBackground(colors.background)
                }
            } else {
                Section {
                    ForEach(Array(playlist.songs.enumerated()), id: \.offset) { index, song in
                        Button {
                            engine.play(songs: playlist.songs, startingAt: index, title: playlist.name)
                        } label: {
                            SongRow(
                                song: song,
                                isActive: engine.currentSong?.videoId == song.videoId
                            )
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .songActions(song)
                        .listRowBackground(colors.background)
                    }
                    .onDelete { offsets in
                        for offset in offsets.sorted(by: >) where playlist.songs.indices.contains(offset) {
                            library.removeSong(playlist.songs[offset], fromPlaylist: playlistId)
                        }
                    }
                    .onMove { source, destination in
                        library.moveSongs(inPlaylist: playlistId, from: source, to: destination)
                    }
                } header: {
                    HStack {
                        Text("Tracks")
                        Spacer()
                        EditButton()
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(colors.background.ignoresSafeArea())
    }

    private func header(_ playlist: LocalPlaylist) -> some View {
        let totalSeconds = playlist.songs.compactMap(\.durationSeconds).reduce(0, +)
        let meta = "\(playlist.songs.count) song\(playlist.songs.count == 1 ? "" : "s")"
            + (totalSeconds > 0 ? " • \(ListeningStats.format(seconds: totalSeconds))" : "")
        return VStack(spacing: 12) {
            ArtworkView(
                url: playlist.songs.first?.thumbnail,
                cornerRadius: 22,
                maxDimension: 700,
                placeholderIcon: "music.note.list"
            )
            .frame(width: 184, height: 184)
            .shadow(color: Color.black.opacity(0.28), radius: 20, x: 0, y: 10)

            Text(playlist.name)
                .font(.title2.weight(.bold))
                .foregroundColor(colors.onSurface)
                .multilineTextAlignment(.center)
                .padding(.horizontal, NestMetrics.gutter)

            Text(meta)
                .font(.caption)
                .foregroundColor(colors.secondary)

            if !playlist.songs.isEmpty {
                PlayShuffleRow(
                    canPlay: true,
                    onPlay: {
                        engine.play(songs: playlist.songs, startingAt: 0, title: playlist.name)
                    },
                    onShuffle: {
                        engine.shufflePlay(songs: playlist.songs, title: playlist.name)
                    }
                ) {
                    EmptyView()
                }
                .padding(.horizontal, NestMetrics.gutter)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}
