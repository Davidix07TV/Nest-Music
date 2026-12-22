//
//  Models.swift
//  Nest Music
//
//  App-level domain models shared by the UI, the library store and the player.
//

import Foundation

struct ArtistRef: Hashable, Codable, Sendable {
    let name: String
    let browseId: String?
}

struct AlbumRef: Hashable, Codable, Sendable {
    let name: String
    let browseId: String
}

/// A playable song. Maps onto Android's `SongItem`.
struct Song: Identifiable, Hashable, Codable, Sendable {
    let videoId: String
    let title: String
    let artists: [ArtistRef]
    let album: AlbumRef?
    let durationText: String?
    let thumbnail: String?
    let isExplicit: Bool

    var id: String { videoId }

    var subtitle: String {
        let names = artists.map(\.name).filter { !$0.isEmpty }
        return names.isEmpty ? "Unknown artist" : names.joined(separator: ", ")
    }

    var durationSeconds: Double? {
        guard let durationText else { return nil }
        let parts = durationText.split(separator: ":").map(String.init)
        let numbers = parts.compactMap(Double.init)
        guard numbers.count == parts.count else { return nil }
        switch numbers.count {
        case 2: return numbers[0] * 60 + numbers[1]
        case 3: return numbers[0] * 3600 + numbers[1] * 60 + numbers[2]
        default: return nil
        }
    }

    func artworkURL(maxDimension: Int = 544) -> URL? {
        guard let thumbnail else { return nil }
        return URL(string: thumbnail.resizedArtwork(maxDimension: maxDimension))
    }
}

/// A lightweight artist reference (name + optional browse id).
struct Artist: Identifiable, Hashable, Codable, Sendable {
    let browseId: String
    let name: String
    let thumbnail: String?

    var id: String { browseId }
}

struct Album: Identifiable, Hashable, Codable, Sendable {
    let browseId: String
    let title: String
    var artist: String?
    let thumbnail: String?
    var year: Int?

    init(browseId: String, title: String, artist: String? = nil, thumbnail: String? = nil, year: Int? = nil) {
        self.browseId = browseId
        self.title = title
        self.artist = artist
        self.thumbnail = thumbnail
        self.year = year
    }

    var id: String { browseId }
}

struct Playlist: Identifiable, Hashable, Codable, Sendable {
    let browseId: String
    let title: String
    let subtitle: String?
    let thumbnail: String?
    var author: String?
    var descriptionText: String?

    init(
        browseId: String,
        title: String,
        subtitle: String? = nil,
        thumbnail: String? = nil,
        author: String? = nil,
        descriptionText: String? = nil
    ) {
        self.browseId = browseId
        self.title = title
        self.subtitle = subtitle
        self.thumbnail = thumbnail
        self.author = author
        self.descriptionText = descriptionText
    }

    var id: String { browseId }
}

/// A single search result entry, mirroring Android's mixed search results.
enum SearchItem: Identifiable, Hashable, Sendable {
    case song(Song)
    case artist(Artist)
    case album(Album)
    case playlist(Playlist)

    var id: String {
        switch self {
        case .song(let song): return "song:\(song.videoId)"
        case .artist(let artist): return "artist:\(artist.browseId)"
        case .album(let album): return "album:\(album.browseId)"
        case .playlist(let playlist): return "playlist:\(playlist.browseId)"
        }
    }
}

/// Any tile that can appear on a Home shelf or in a carousel.
enum HomeItem: Identifiable, Hashable, Sendable {
    case song(Song)
    case album(Album)
    case artist(Artist)
    case playlist(Playlist)

    var id: String {
        switch self {
        case .song(let song): return "song:\(song.videoId)"
        case .album(let album): return "album:\(album.browseId)"
        case .artist(let artist): return "artist:\(artist.browseId)"
        case .playlist(let playlist): return "playlist:\(playlist.browseId)"
        }
    }

    var title: String {
        switch self {
        case .song(let song): return song.title
        case .album(let album): return album.title
        case .artist(let artist): return artist.name
        case .playlist(let playlist): return playlist.title
        }
    }

    var subtitle: String {
        switch self {
        case .song(let song): return song.subtitle
        case .album(let album): return album.artist ?? "Album"
        case .artist: return "Artist"
        case .playlist(let playlist): return playlist.author ?? playlist.subtitle ?? "Playlist"
        }
    }

    var thumbnail: String? {
        switch self {
        case .song(let song): return song.thumbnail
        case .album(let album): return album.thumbnail
        case .artist(let artist): return artist.thumbnail
        case .playlist(let playlist): return playlist.thumbnail
        }
    }

    var song: Song? {
        if case .song(let song) = self { return song }
        return nil
    }
}

/// A shelf on the home screen (quick picks, moods & genres, ...).
struct HomeShelf: Identifiable, Hashable, Sendable {
    let id: String
    let title: String?
    let items: [HomeItem]

    var songs: [Song] { items.compactMap(\.song) }
}

struct HomeChip: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let browseId: String?
    let params: String?
}

struct HomePage: Sendable {
    let shelves: [HomeShelf]
    let chips: [HomeChip]
}

struct AlbumDetail: Sendable {
    let album: Album
    let artists: [ArtistRef]
    let songs: [Song]
    let descriptionText: String?
}

struct ArtistDetail: Sendable {
    let artist: Artist
    let descriptionText: String?
    let topSongs: [Song]
    let albums: [Album]
    let singles: [Album]
    let playlists: [Playlist]
    let similarArtists: [Artist]
}

struct PlaylistDetail: Sendable {
    let playlist: Playlist
    let songs: [Song]
}

struct LyricLine: Identifiable, Hashable, Sendable {
    let id: Int
    let time: Double?
    let text: String
}

struct Lyrics: Equatable, Sendable {
    let lines: [LyricLine]
    let provider: String
    let isSynced: Bool
}

/// Every push destination reachable from a tab's navigation stack.
enum AppRoute: Hashable {
    case album(String)
    case artist(String)
    case playlist(browseId: String, title: String, thumbnail: String?)
    case localPlaylist(UUID)
    case history
    case stats
    case wrapped
    case settings
    case downloads
}

extension Song {
    static let placeholder = Song(
        videoId: "",
        title: "—",
        artists: [ArtistRef(name: "—", browseId: nil)],
        album: nil,
        durationText: nil,
        thumbnail: nil,
        isExplicit: false
    )
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }

    /// YouTube returns artwork URLs with size parameters. Ask for a sharper copy
    /// for full-size covers without changing the signature of the URL.
    func resizedArtwork(maxDimension: Int) -> String {
        var value = replacingOccurrences(
            of: #"=w\d+-h\d+"#,
            with: "=w\(maxDimension)-h\(maxDimension)",
            options: .regularExpression
        )
        if value.range(of: #"=s\d+"#, options: .regularExpression) != nil {
            value = value.replacingOccurrences(
                of: #"=s\d+"#,
                with: "=s\(maxDimension)",
                options: .regularExpression
            )
        }
        return value
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

func formatDuration(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let total = Int(seconds.rounded())
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let secs = total % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%d:%02d", minutes, secs)
}
