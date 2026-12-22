//
//  LibraryView.swift
//  Nest Music
//
//  On-device library: liked songs, local and saved playlists, saved albums and
//  artists, downloads, history and stats links.
//

import Foundation
import SwiftUI

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case playlists = "Playlists"
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case downloads = "Downloads"

    var id: String { rawValue }
}

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadStore
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors

    @State private var filter: LibraryFilter = .all
    @State private var showNewPlaylist = false
    @State private var renameTarget: LocalPlaylist?
    @State private var deleteTarget: LocalPlaylist?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                filterRow
                filterContent
            }
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showNewPlaylist = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundColor(colors.onSurface)
                }
                .accessibilityLabel("New playlist")

                NavigationLink(value: AppRoute.settings) {
                    Image(systemName: "gearshape")
                        .foregroundColor(colors.onSurface)
                }
                .accessibilityLabel("Settings")
            }
        }
        .sheet(isPresented: $showNewPlaylist) {
            PlaylistNameSheet(title: "New playlist") { name in
                library.createPlaylist(name: name)
                filter = .playlists
            }
        }
        .sheet(item: $renameTarget) { playlist in
            PlaylistNameSheet(title: "Rename playlist", initialName: playlist.name) { name in
                library.renamePlaylist(id: playlist.id, name: name)
            }
        }
        .alert(
            "Delete “\(deleteTarget?.name ?? "playlist")”?",
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            )
        ) {
            Button("Delete", role: .destructive) {
                if let target = deleteTarget {
                    library.deletePlaylist(id: target.id)
                }
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) {
                deleteTarget = nil
            }
        } message: {
            Text("The playlist is removed from your library. Songs and downloads are kept.")
        }
    }

    // MARK: - Filter bar

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases) { option in
                    NestChip(title: option.rawValue, isSelected: filter == option) {
                        filter = option
                    }
                }
            }
            .padding(.horizontal, NestMetrics.gutter)
        }
    }

    // MARK: - Content switch

    @ViewBuilder
    private var filterContent: some View {
        switch filter {
        case .all:
            allContent
        case .playlists:
            playlistsContent
        case .songs:
            songsContent
        case .albums:
            albumsContent
        case .artists:
            artistsContent
        case .downloads:
            DownloadsListView()
        }
    }

    // MARK: - All

    @ViewBuilder
    private var allContent: some View {
        hubGrid

        if library.playlists.isEmpty && library.likedSongs.isEmpty && library.savedAlbums.isEmpty
            && library.savedArtists.isEmpty && library.savedPlaylists.isEmpty && downloads.downloads.isEmpty {
            MessageView(
                icon: "books.vertical",
                title: "Your library is empty",
                message: "Like songs, save albums and artists, or create a playlist. Everything stays on this device."
            )
            .padding(.top, 8)
        } else {
            if !library.playlists.isEmpty {
                sectionHeader("Your playlists", actionTitle: library.playlists.count > 4 ? "See all" : nil) {
                    filter = .playlists
                }
                VStack(spacing: 0) {
                    ForEach(Array(library.playlists.prefix(4))) { playlist in
                        localPlaylistRow(playlist)
                    }
                }
            }

            if !library.likedSongs.isEmpty {
                sectionHeader("Liked Songs", actionTitle: "See all") {
                    filter = .songs
                }
                VStack(spacing: 0) {
                    ForEach(Array(library.likedSongs.prefix(5).enumerated()), id: \.offset) { index, song in
                        songButton(song, songs: library.likedSongs, index: index, title: "Liked Songs")
                    }
                }
            }

            if !library.savedAlbums.isEmpty {
                sectionHeader("Saved albums", actionTitle: "See all") {
                    filter = .albums
                }
                VStack(spacing: 0) {
                    ForEach(Array(library.savedAlbums.prefix(4))) { album in
                        albumRow(album)
                    }
                }
            }

            if !library.savedArtists.isEmpty {
                sectionHeader("Saved artists", actionTitle: "See all") {
                    filter = .artists
                }
                VStack(spacing: 0) {
                    ForEach(Array(library.savedArtists.prefix(4))) { artist in
                        artistRow(artist)
                    }
                }
            }

            if !library.savedPlaylists.isEmpty {
                sectionHeader("Saved playlists", actionTitle: "See all") {
                    filter = .playlists
                }
                VStack(spacing: 0) {
                    ForEach(Array(library.savedPlaylists.prefix(4))) { playlist in
                        onlinePlaylistRow(playlist)
                    }
                }
            }
        }
    }

    private var hubGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            spacing: 12
        ) {
            Button {
                filter = .songs
            } label: {
                hubTile(
                    title: "Liked Songs",
                    subtitle: "\(library.likedSongs.count) song\(library.likedSongs.count == 1 ? "" : "s")",
                    icon: "heart.fill",
                    tint: colors.primary
                )
            }
            .buttonStyle(.plain)

            NavigationLink(value: AppRoute.history) {
                hubTile(
                    title: "History",
                    subtitle: "\(library.history.count) play\(library.history.count == 1 ? "" : "s")",
                    icon: "clock.arrow.circlepath",
                    tint: colors.onSurface
                )
            }
            .buttonStyle(.plain)

            NavigationLink(value: AppRoute.stats) {
                hubTile(
                    title: "Stats",
                    subtitle: ListeningStats.format(seconds: ListeningStats.totalSeconds(library.stats)),
                    icon: "chart.bar.fill",
                    tint: colors.onSurface
                )
            }
            .buttonStyle(.plain)

            Button {
                filter = .downloads
            } label: {
                hubTile(
                    title: "Downloads",
                    subtitle: downloads.downloads.isEmpty ? "Offline" : downloads.formattedSize,
                    icon: "arrow.down.circle.fill",
                    tint: colors.onSurface
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func hubTile(title: String, subtitle: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(colors.surfaceContainerHighest))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .contentShape(Rectangle())
    }

    // MARK: - Playlists

    @ViewBuilder
    private var playlistsContent: some View {
        Button {
            showNewPlaylist = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundColor(colors.primary)
                Text("New playlist")
                    .font(.body.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                Spacer()
            }
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if library.playlists.isEmpty && library.savedPlaylists.isEmpty {
            MessageView(
                icon: "music.note.list",
                title: "No playlists yet",
                message: "Create a playlist and add songs from any song menu or detail screen."
            )
            .padding(.top, 12)
        } else {
            if !library.playlists.isEmpty {
                sectionHeader("Your playlists")
                VStack(spacing: 0) {
                    ForEach(library.playlists) { playlist in
                        localPlaylistRow(playlist)
                    }
                }
            }
            if !library.savedPlaylists.isEmpty {
                sectionHeader("Saved playlists")
                VStack(spacing: 0) {
                    ForEach(library.savedPlaylists) { playlist in
                        onlinePlaylistRow(playlist)
                    }
                }
            }
        }
    }

    // MARK: - Songs

    private var otherKnownSongs: [Song] {
        library.allKnownSongs.filter { !library.isLiked($0) }
    }

    @ViewBuilder
    private var songsContent: some View {
        if library.likedSongs.isEmpty && otherKnownSongs.isEmpty {
            MessageView(
                icon: "heart",
                title: "No songs yet",
                message: "Tap the heart on any song to add it to Liked Songs."
            )
            .padding(.top, 12)
        } else {
            if !library.likedSongs.isEmpty {
                PlayShuffleRow(
                    canPlay: true,
                    onPlay: {
                        engine.play(songs: library.likedSongs, startingAt: 0, title: "Liked Songs")
                    },
                    onShuffle: {
                        engine.shufflePlay(songs: library.likedSongs, title: "Liked Songs")
                    }
                ) {
                    EmptyView()
                }
                .padding(.horizontal, NestMetrics.gutter)

                sectionHeader("Liked Songs • \(library.likedSongs.count)")
                VStack(spacing: 0) {
                    ForEach(Array(library.likedSongs.enumerated()), id: \.offset) { index, song in
                        songButton(song, songs: library.likedSongs, index: index, title: "Liked Songs")
                    }
                }
            }

            if !otherKnownSongs.isEmpty {
                sectionHeader("From your playlists & history")
                VStack(spacing: 0) {
                    ForEach(Array(otherKnownSongs.enumerated()), id: \.offset) { index, song in
                        songButton(song, songs: otherKnownSongs, index: index, title: "Your songs")
                    }
                }
            }
        }
    }

    // MARK: - Albums / Artists

    @ViewBuilder
    private var albumsContent: some View {
        if library.savedAlbums.isEmpty {
            MessageView(
                icon: "square.stack",
                title: "No saved albums",
                message: "Open an album and tap Save to find it here."
            )
            .padding(.top, 12)
        } else {
            VStack(spacing: 0) {
                ForEach(library.savedAlbums) { album in
                    albumRow(album)
                }
            }
        }
    }

    @ViewBuilder
    private var artistsContent: some View {
        if library.savedArtists.isEmpty {
            MessageView(
                icon: "person.2.fill",
                title: "No saved artists",
                message: "Open an artist and tap Follow to find them here."
            )
            .padding(.top, 12)
        } else {
            VStack(spacing: 0) {
                ForEach(library.savedArtists) { artist in
                    artistRow(artist)
                }
            }
        }
    }

    // MARK: - Rows

    private func sectionHeader(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) -> some View {
        HStack {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundColor(colors.onSurface)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.primary)
            }
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func localPlaylistRow(_ playlist: LocalPlaylist) -> some View {
        NavigationLink(value: AppRoute.localPlaylist(playlist.id)) {
            CollectionRow(
                title: playlist.name,
                subtitle: "\(playlist.songs.count) song\(playlist.songs.count == 1 ? "" : "s")",
                thumbnail: playlist.songs.first?.thumbnail,
                placeholderIcon: "music.note.list"
            )
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.vertical, 7)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                renameTarget = playlist
            } label: {
                Label("Rename playlist", systemImage: "pencil")
            }
            Button(role: .destructive) {
                deleteTarget = playlist
            } label: {
                Label("Delete playlist", systemImage: "trash")
            }
        }
    }

    private func onlinePlaylistRow(_ playlist: Playlist) -> some View {
        NavigationLink(value: AppRoute.playlist(browseId: playlist.browseId, title: playlist.title, thumbnail: playlist.thumbnail)) {
            CollectionRow(
                title: playlist.title,
                subtitle: playlist.author ?? playlist.subtitle ?? "Playlist",
                thumbnail: playlist.thumbnail,
                placeholderIcon: "music.note.list"
            )
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.vertical, 7)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                library.toggleSavedPlaylist(playlist)
            } label: {
                Label("Remove from library", systemImage: "bookmark.slash")
            }
        }
    }

    private func albumRow(_ album: Album) -> some View {
        NavigationLink(value: AppRoute.album(album.browseId)) {
            CollectionRow(
                title: album.title,
                subtitle: album.artist ?? "Album",
                thumbnail: album.thumbnail,
                placeholderIcon: "square.stack"
            )
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.vertical, 7)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                library.toggleAlbum(album)
            } label: {
                Label("Remove from library", systemImage: "bookmark.slash")
            }
        }
    }

    private func artistRow(_ artist: Artist) -> some View {
        NavigationLink(value: AppRoute.artist(artist.browseId)) {
            CollectionRow(
                title: artist.name,
                subtitle: "Artist",
                thumbnail: artist.thumbnail,
                isCircle: true
            )
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.vertical, 7)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                library.toggleArtist(artist)
            } label: {
                Label("Remove from library", systemImage: "bookmark.slash")
            }
        }
    }

    private func songButton(_ song: Song, songs: [Song], index: Int, title: String) -> some View {
        Button {
            engine.play(songs: songs, startingAt: index, title: title)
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
    }
}
