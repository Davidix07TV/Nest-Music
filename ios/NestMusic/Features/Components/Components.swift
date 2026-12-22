//
//  Components.swift
//  Nest Music
//
//  Shared Nest-style UI building blocks: artwork, rows, shelves, sheets and
//  song actions (queue, likes, playlists, offline downloads).
//

import SwiftUI

/// Async-loaded artwork with a themed placeholder while the image downloads.
struct ArtworkView: View {
    let url: String?
    var cornerRadius: CGFloat = 12
    var maxDimension: Int = 544
    var placeholderIcon: String = "music.note"

    @Environment(\.nestColors) private var colors

    private var resolvedURL: URL? {
        guard let url, !url.isEmpty else { return nil }
        return URL(string: url.resizedArtwork(maxDimension: maxDimension)) ?? URL(string: url)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(colors.surfaceContainerHigh)

                if let resolvedURL {
                    AsyncImage(url: resolvedURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipped()
                        case .failure:
                            placeholder
                        case .empty:
                            ProgressView()
                                .tint(colors.primary)
                                .opacity(0.7)
                        @unknown default:
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    private var placeholder: some View {
        Image(systemName: placeholderIcon)
            .font(.title2)
            .foregroundColor(colors.primary)
    }
}

/// A song row: index (optional), artwork, title, artist, offline badge and duration.
struct SongRow: View {
    let song: Song
    var isActive: Bool = false
    var showIndex: Int? = nil
    var trailingText: String? = nil

    @Environment(\.nestColors) private var colors
    @EnvironmentObject private var downloads: DownloadStore

    var body: some View {
        HStack(spacing: 12) {
            if let showIndex {
                Text("\(showIndex)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(isActive ? colors.primary : colors.secondary)
                    .frame(width: 22, alignment: .trailing)
            }

            ArtworkView(url: song.thumbnail, cornerRadius: 8, maxDimension: 200)
                .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(song.title)
                        .font(.body.weight(isActive ? .semibold : .medium))
                        .foregroundColor(isActive ? colors.primary : colors.onSurface)
                        .lineLimit(1)
                    if song.isExplicit {
                        Text("E")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(colors.secondary.opacity(0.25))
                            .foregroundColor(colors.onSurface)
                            .cornerRadius(3)
                    }
                }
                Text(trailingText ?? song.subtitle)
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if let progress = downloads.downloadProgress(for: song) {
                ProgressView(value: progress)
                    .progressViewStyle(.circular)
                    .scaleEffect(0.65)
                    .tint(colors.primary)
            } else if downloads.isDownloaded(song) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption)
                    .foregroundColor(colors.primary)
            }

            if let duration = song.durationText {
                Text(duration)
                    .font(.caption.monospacedDigit())
                    .foregroundColor(colors.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// A collection (album, playlist, artist) row used in Library, Search and sheets.
struct CollectionRow: View {
    let title: String
    var subtitle: String? = nil
    let thumbnail: String?
    var isCircle: Bool = false
    var placeholderIcon: String = "music.note"

    @Environment(\.nestColors) private var colors

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(
                url: thumbnail,
                cornerRadius: isCircle ? 28 : 10,
                maxDimension: 200,
                placeholderIcon: isCircle ? "person.fill" : placeholderIcon
            )
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(colors.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// A square tile for a Home shelf or carousel. Songs play on tap; the other
/// kinds push their detail screen through the enclosing NavigationStack.
struct HomeItemTile: View {
    let item: HomeItem
    var width: CGFloat = 148
    let onSongTap: (Song) -> Void

    @Environment(\.nestColors) private var colors

    @ViewBuilder
    var body: some View {
        switch item {
        case .song(let song):
            Button {
                onSongTap(song)
            } label: {
                tile(title: song.title, subtitle: song.subtitle, thumbnail: song.thumbnail, isCircle: false, icon: "music.note")
            }
            .buttonStyle(.plain)
        case .album(let album):
            NavigationLink(value: AppRoute.album(album.browseId)) {
                tile(title: album.title, subtitle: album.artist ?? "Album", thumbnail: album.thumbnail, isCircle: false, icon: "square.stack")
            }
            .buttonStyle(.plain)
        case .artist(let artist):
            NavigationLink(value: AppRoute.artist(artist.browseId)) {
                tile(title: artist.name, subtitle: "Artist", thumbnail: artist.thumbnail, isCircle: true, icon: "person.fill")
            }
            .buttonStyle(.plain)
        case .playlist(let playlist):
            NavigationLink(value: AppRoute.playlist(browseId: playlist.browseId, title: playlist.title, thumbnail: playlist.thumbnail)) {
                tile(title: playlist.title, subtitle: playlist.author ?? playlist.subtitle ?? "Playlist", thumbnail: playlist.thumbnail, isCircle: false, icon: "music.note.list")
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(title: String, subtitle: String, thumbnail: String?, isCircle: Bool, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ArtworkView(
                url: thumbnail,
                cornerRadius: isCircle ? width / 2 : 12,
                maxDimension: 400,
                placeholderIcon: icon
            )
            .frame(width: width, height: width)

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(colors.onSurface)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(width: width, alignment: .leading)

            Text(subtitle)
                .font(.caption)
                .foregroundColor(colors.secondary)
                .lineLimit(1)
                .frame(width: width, alignment: .leading)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Horizontal carousel of `HomeItemTile`s.
struct ShelfView: View {
    let shelf: HomeShelf
    let onSongTap: (Song) -> Void

    @Environment(\.nestColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title = shelf.title, !title.isEmpty {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(colors.onSurface)
                    .padding(.horizontal, NestMetrics.gutter)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(shelf.items) { item in
                        HomeItemTile(item: item, width: 148, onSongTap: onSongTap)
                    }
                }
                .padding(.horizontal, NestMetrics.gutter)
            }
        }
    }
}

/// Filter / category pill.
struct NestChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.nestColors) private var colors

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? colors.onPrimary : colors.onSurface)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(isSelected ? colors.primary : colors.surfaceContainerHigh)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Compact quick action used in the Home hero and Library hub.
struct QuickActionLabel: View {
    let title: String
    let icon: String
    var tint: Color? = nil

    @Environment(\.nestColors) private var colors

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(tint ?? colors.primary)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundColor(colors.onSurface)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .contentShape(Rectangle())
    }
}

/// Primary pill button (Play).
struct PrimaryPillButton: View {
    let title: String
    var icon: String = "play.fill"
    var enabled: Bool = true
    let action: () -> Void

    @Environment(\.nestColors) private var colors

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundColor(colors.onPrimary)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Capsule().fill(colors.primary.opacity(enabled ? 1 : 0.4)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Play + Shuffle action row shared by album, playlist and artist headers.
struct PlayShuffleRow<Extra: View>: View {
    let canPlay: Bool
    let onPlay: () -> Void
    let onShuffle: () -> Void
    let extra: () -> Extra

    @Environment(\.nestColors) private var colors

    init(canPlay: Bool, onPlay: @escaping () -> Void, onShuffle: @escaping () -> Void, @ViewBuilder extra: @escaping () -> Extra) {
        self.canPlay = canPlay
        self.onPlay = onPlay
        self.onShuffle = onShuffle
        self.extra = extra
    }

    var body: some View {
        HStack(spacing: 12) {
            PrimaryPillButton(title: "Play", icon: "play.fill", enabled: canPlay, action: onPlay)
            Button(action: onShuffle) {
                Image(systemName: "shuffle")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(colors.onSurface)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(colors.surfaceContainerHigh))
            }
            .buttonStyle(.plain)
            .disabled(!canPlay)
            .opacity(canPlay ? 1 : 0.4)
            Spacer(minLength: 0)
            extra()
        }
    }
}

/// Loading state with a subtle spinner.
struct LoadingView: View {
    var label: String = "Loading…"
    @Environment(\.nestColors) private var colors

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(colors.primary)
            Text(label)
                .font(.footnote)
                .foregroundColor(colors.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

/// Empty or error state with an optional retry action.
struct MessageView: View {
    let icon: String
    let title: String
    let message: String?
    var retryTitle: String? = nil
    var onRetry: (() -> Void)? = nil

    @Environment(\.nestColors) private var colors

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .regular))
                .foregroundColor(colors.primary)
            Text(title)
                .font(.headline)
                .foregroundColor(colors.onSurface)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .multilineTextAlignment(.center)
            }
            if let onRetry {
                Button(action: onRetry) {
                    Text(retryTitle ?? "Try again")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.onPrimary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(colors.primary))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

/// Small labeled action used in the full player.
struct PlayerCircleButton: View {
    let icon: String
    var isActive: Bool = false
    var size: CGFloat = 44
    let action: () -> Void

    @Environment(\.nestColors) private var colors

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundColor(isActive ? colors.primary : colors.onSurface)
                .frame(width: size, height: size)
                .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.9)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Playlist sheets

/// Create or rename a local playlist.
struct PlaylistNameSheet: View {
    let title: String
    let initialName: String
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(title: String, initialName: String = "", onSave: @escaping (String) -> Void) {
        self.title = title
        self.initialName = initialName
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Playlist name", text: $name)
                        .textInputAutocapitalization(.words)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmed
                        guard !trimmed.isEmpty else { return }
                        onSave(trimmed)
                        dismiss()
                    }
                    .disabled(name.trimmed.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Choose a local playlist (or create one) for a song.
struct AddToPlaylistSheet: View {
    let song: Song

    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("New playlist") {
                    HStack {
                        TextField("Playlist name", text: $newName)
                            .textInputAutocapitalization(.words)
                        Button("Create") {
                            let playlist = library.createPlaylist(name: newName)
                            library.add(song, toPlaylist: playlist.id)
                            dismiss()
                        }
                        .disabled(newName.trimmed.isEmpty)
                    }
                }

                Section("Your playlists") {
                    if library.playlists.isEmpty {
                        Text("No playlists yet. Create one above.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(library.playlists) { playlist in
                            Button {
                                library.add(song, toPlaylist: playlist.id)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(playlist.name)
                                            .foregroundColor(.primary)
                                        Text("\(playlist.songs.count) song\(playlist.songs.count == 1 ? "" : "s")")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    if playlist.songs.contains(where: { $0.videoId == song.videoId }) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.accentColor)
                                    } else {
                                        Image(systemName: "plus.circle")
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add to playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Song context menu

private struct SongActionsModifier: ViewModifier {
    let song: Song

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadStore
    @State private var showPlaylistPicker = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button {
                    engine.playNext(song)
                } label: {
                    Label("Play next", systemImage: "forward.end")
                }

                Button {
                    engine.addToQueue(song)
                } label: {
                    Label("Add to queue", systemImage: "text.append")
                }

                Button {
                    showPlaylistPicker = true
                } label: {
                    Label("Add to playlist", systemImage: "text.badge.plus")
                }

                Divider()

                Button {
                    library.toggleLike(song)
                } label: {
                    Label(library.isLiked(song) ? "Remove from Liked Songs" : "Add to Liked Songs", systemImage: library.isLiked(song) ? "heart.slash" : "heart")
                }

                downloadAction
            }
            .sheet(isPresented: $showPlaylistPicker) {
                AddToPlaylistSheet(song: song)
            }
    }

    @ViewBuilder
    private var downloadAction: some View {
        if downloads.isDownloading(song) {
            Button(role: .destructive) {
                downloads.cancelDownload(song)
            } label: {
                Label("Cancel download", systemImage: "xmark.circle")
            }
        } else if downloads.isDownloaded(song) {
            Button(role: .destructive) {
                downloads.delete(song)
            } label: {
                Label("Remove download", systemImage: "trash")
            }
        } else {
            Button {
                downloads.download(song)
            } label: {
                Label("Download", systemImage: "arrow.down.circle")
            }
        }
    }
}

extension View {
    /// Long-press menu with queue, playlist, like and download actions.
    func songActions(_ song: Song) -> some View {
        modifier(SongActionsModifier(song: song))
    }
}
