//
//  LibraryStore.swift
//  Nest Music
//
//  Local library persisted as JSON in Application Support: liked songs, local
//  playlists, saved albums/artists/playlists, listening history and stats.
//

import Combine
import Foundation

struct LocalPlaylist: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var songs: [Song]
    let createdAt: Date
    var updatedAt: Date
}

struct HistoryEntry: Identifiable, Codable, Hashable {
    let id: UUID
    let song: Song
    let playedAt: Date
}

struct SongStat: Codable, Hashable {
    var song: Song
    var playCount: Int
    var secondsListened: Double
    var lastPlayed: Date
}

private struct LibrarySnapshot: Codable {
    var likedSongs: [Song] = []
    var playlists: [LocalPlaylist] = []
    var history: [HistoryEntry] = []
    var stats: [String: SongStat] = [:]
    var savedAlbums: [Album] = []
    var savedArtists: [Artist] = []
    var savedPlaylists: [Playlist] = []
    var recentSearches: [String] = []
}

@MainActor
final class LibraryStore: ObservableObject {
    static let shared = LibraryStore()

    @Published private(set) var likedSongs: [Song] = []
    @Published private(set) var playlists: [LocalPlaylist] = []
    @Published private(set) var history: [HistoryEntry] = []
    @Published private(set) var stats: [String: SongStat] = [:]
    @Published private(set) var savedAlbums: [Album] = []
    @Published private(set) var savedArtists: [Artist] = []
    @Published private(set) var savedPlaylists: [Playlist] = []
    @Published private(set) var recentSearches: [String] = []

    private let directoryURL: URL
    private let snapshotURL: URL

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        directoryURL = base.appendingPathComponent("NestMusic", isDirectory: true)
        snapshotURL = directoryURL.appendingPathComponent("library.json")
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: snapshotURL),
              let snapshot = try? JSONDecoder().decode(LibrarySnapshot.self, from: data) else {
            return
        }
        likedSongs = snapshot.likedSongs
        playlists = snapshot.playlists
        history = snapshot.history
        stats = snapshot.stats
        savedAlbums = snapshot.savedAlbums
        savedArtists = snapshot.savedArtists
        savedPlaylists = snapshot.savedPlaylists
        recentSearches = snapshot.recentSearches
    }

    private func persist() {
        let snapshot = LibrarySnapshot(
            likedSongs: likedSongs,
            playlists: playlists,
            history: history,
            stats: stats,
            savedAlbums: savedAlbums,
            savedArtists: savedArtists,
            savedPlaylists: savedPlaylists,
            recentSearches: recentSearches
        )
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: snapshotURL, options: .atomic)
        } catch {
            // Persistence is best-effort; playback and browsing keep working.
        }
    }

    // MARK: - Likes

    func isLiked(_ song: Song) -> Bool {
        likedSongs.contains { $0.videoId == song.videoId }
    }

    func like(_ song: Song) {
        guard !isLiked(song) else { return }
        likedSongs.insert(song, at: 0)
        persist()
    }

    func toggleLike(_ song: Song) {
        if let index = likedSongs.firstIndex(where: { $0.videoId == song.videoId }) {
            likedSongs.remove(at: index)
        } else {
            likedSongs.insert(song, at: 0)
        }
        persist()
    }

    // MARK: - Local playlists

    @discardableResult
    func createPlaylist(name: String) -> LocalPlaylist {
        let title = name.trimmed
        let playlist = LocalPlaylist(
            id: UUID(),
            name: title.isEmpty ? "New playlist" : title,
            songs: [],
            createdAt: Date(),
            updatedAt: Date()
        )
        playlists.insert(playlist, at: 0)
        persist()
        return playlist
    }

    func playlist(id: UUID) -> LocalPlaylist? {
        playlists.first { $0.id == id }
    }

    func deletePlaylist(id: UUID) {
        playlists.removeAll { $0.id == id }
        persist()
    }

    func renamePlaylist(id: UUID, name: String) {
        let title = name.trimmed
        guard !title.isEmpty, let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].name = title
        playlists[index].updatedAt = Date()
        persist()
    }

    /// Returns false when the song is already in the playlist.
    @discardableResult
    func add(_ song: Song, toPlaylist id: UUID) -> Bool {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return false }
        guard !playlists[index].songs.contains(where: { $0.videoId == song.videoId }) else { return false }
        playlists[index].songs.append(song)
        playlists[index].updatedAt = Date()
        persist()
        return true
    }

    func removeSong(_ song: Song, fromPlaylist id: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].songs.removeAll { $0.videoId == song.videoId }
        playlists[index].updatedAt = Date()
        persist()
    }

    func moveSongs(inPlaylist id: UUID, from source: IndexSet, to destination: Int) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        var songs = playlists[index].songs
        let moving = source.map { songs[$0] }
        for offset in source.reversed() {
            songs.remove(at: offset)
        }
        let adjusted = destination - source.filter { $0 < destination }.count
        let target = max(0, min(adjusted, songs.count))
        songs.insert(contentsOf: moving, at: target)
        playlists[index].songs = songs
        playlists[index].updatedAt = Date()
        persist()
    }

    // MARK: - Saved online collections

    func isAlbumSaved(_ albumId: String) -> Bool {
        savedAlbums.contains { $0.browseId == albumId }
    }

    func toggleAlbum(_ album: Album, artists: [ArtistRef] = []) {
        if let index = savedAlbums.firstIndex(where: { $0.browseId == album.browseId }) {
            savedAlbums.remove(at: index)
        } else {
            var copy = album
            if copy.artist == nil {
                copy.artist = artists.map(\.name).joined(separator: ", ").nilIfEmpty
            }
            savedAlbums.insert(copy, at: 0)
        }
        persist()
    }

    func isArtistSaved(_ artistId: String) -> Bool {
        savedArtists.contains { $0.browseId == artistId }
    }

    func toggleArtist(_ artist: Artist) {
        if let index = savedArtists.firstIndex(where: { $0.browseId == artist.browseId }) {
            savedArtists.remove(at: index)
        } else {
            savedArtists.insert(artist, at: 0)
        }
        persist()
    }

    func isPlaylistSaved(_ browseId: String) -> Bool {
        savedPlaylists.contains { $0.browseId == browseId }
    }

    func toggleSavedPlaylist(_ playlist: Playlist) {
        if let index = savedPlaylists.firstIndex(where: { $0.browseId == playlist.browseId }) {
            savedPlaylists.remove(at: index)
        } else {
            savedPlaylists.insert(playlist, at: 0)
        }
        persist()
    }

    // MARK: - Listening history and stats

    func recordPlay(_ song: Song) {
        let now = Date()
        history.insert(HistoryEntry(id: UUID(), song: song, playedAt: now), at: 0)
        if history.count > 200 {
            history = Array(history.prefix(200))
        }
        var stat = stats[song.videoId] ?? SongStat(song: song, playCount: 0, secondsListened: 0, lastPlayed: now)
        stat.song = song
        stat.playCount += 1
        stat.lastPlayed = now
        stats[song.videoId] = stat
        persist()
    }

    func addListeningTime(_ song: Song, seconds: Double) {
        guard seconds > 0 else { return }
        let now = Date()
        var stat = stats[song.videoId] ?? SongStat(song: song, playCount: 0, secondsListened: 0, lastPlayed: now)
        stat.song = song
        stat.secondsListened += seconds
        stat.lastPlayed = now
        stats[song.videoId] = stat
        persist()
    }

    func clearHistory() {
        history.removeAll()
        persist()
    }

    func clearListeningData() {
        history.removeAll()
        stats.removeAll()
        persist()
    }

    var allKnownSongs: [Song] {
        var seen = Set<String>()
        var result: [Song] = []
        func add(_ song: Song) {
            if seen.insert(song.videoId).inserted {
                result.append(song)
            }
        }
        likedSongs.forEach(add)
        playlists.forEach { $0.songs.forEach(add) }
        history.forEach { add($0.song) }
        return result
    }

    // MARK: - Recent searches

    func addRecentSearch(_ query: String) {
        let value = query.trimmed
        guard !value.isEmpty else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(value) == .orderedSame }
        recentSearches.insert(value, at: 0)
        if recentSearches.count > 8 {
            recentSearches = Array(recentSearches.prefix(8))
        }
        persist()
    }

    func clearRecentSearches() {
        recentSearches.removeAll()
        persist()
    }
}
