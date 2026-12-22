//
//  ListeningStats.swift
//  Nest Music
//
//  Aggregations shared by the Stats screen and Nest Wrapped.
//

import Foundation

struct AlbumListeningStat: Identifiable, Hashable, Sendable {
    let name: String
    let artist: String?
    let thumbnail: String?
    let browseId: String?
    var seconds: Double
    var playCount: Int

    var id: String { name.lowercased() }
}

struct ArtistListeningStat: Identifiable, Hashable, Sendable {
    let name: String
    let thumbnail: String?
    let browseId: String?
    var seconds: Double
    var playCount: Int

    var id: String { name.lowercased() }
}

enum ListeningStats {
    static func totalSeconds(_ stats: [String: SongStat]) -> Double {
        stats.values.reduce(0) { $0 + $1.secondsListened }
    }

    static func totalPlays(_ stats: [String: SongStat]) -> Int {
        stats.values.reduce(0) { $0 + $1.playCount }
    }

    static func totalMinutes(_ stats: [String: SongStat]) -> Int {
        Int((totalSeconds(stats) / 60.0).rounded())
    }

    static func topSongs(_ stats: [String: SongStat], limit: Int? = nil) -> [SongStat] {
        let sorted = stats.values.sorted { first, second in
            if first.secondsListened != second.secondsListened {
                return first.secondsListened > second.secondsListened
            }
            if first.playCount != second.playCount {
                return first.playCount > second.playCount
            }
            return first.lastPlayed > second.lastPlayed
        }
        if let limit { return Array(sorted.prefix(limit)) }
        return sorted
    }

    static func topAlbums(_ stats: [String: SongStat], limit: Int? = nil) -> [AlbumListeningStat] {
        var grouped: [String: AlbumListeningStat] = [:]
        for stat in stats.values {
            guard let albumName = stat.song.album?.name.trimmed, !albumName.isEmpty else { continue }
            let key = albumName.lowercased()
            if var existing = grouped[key] {
                existing.seconds += stat.secondsListened
                existing.playCount += stat.playCount
                grouped[key] = existing
            } else {
                grouped[key] = AlbumListeningStat(
                    name: albumName,
                    artist: stat.song.artists.map(\.name).filter { !$0.isEmpty }.joined(separator: ", ").nilIfEmpty,
                    thumbnail: stat.song.thumbnail,
                    browseId: stat.song.album?.browseId.nilIfEmpty,
                    seconds: stat.secondsListened,
                    playCount: stat.playCount
                )
            }
        }
        let sorted = grouped.values.sorted { first, second in
            if first.seconds != second.seconds { return first.seconds > second.seconds }
            return first.playCount > second.playCount
        }
        if let limit { return Array(sorted.prefix(limit)) }
        return sorted
    }

    static func topArtists(_ stats: [String: SongStat], limit: Int? = nil) -> [ArtistListeningStat] {
        var grouped: [String: ArtistListeningStat] = [:]
        for stat in stats.values {
            let artists = stat.song.artists.filter { !$0.name.trimmed.isEmpty }
            for artist in artists {
                let name = artist.name.trimmed
                let key = name.lowercased()
                if var existing = grouped[key] {
                    existing.seconds += stat.secondsListened
                    existing.playCount += stat.playCount
                    grouped[key] = existing
                } else {
                    grouped[key] = ArtistListeningStat(
                        name: name,
                        thumbnail: stat.song.thumbnail,
                        browseId: artist.browseId?.nilIfEmpty,
                        seconds: stat.secondsListened,
                        playCount: stat.playCount
                    )
                }
            }
        }
        let sorted = grouped.values.sorted { first, second in
            if first.seconds != second.seconds { return first.seconds > second.seconds }
            return first.playCount > second.playCount
        }
        if let limit { return Array(sorted.prefix(limit)) }
        return sorted
    }

    /// "45m", "12h 05m" or "1,234 min" when `alwaysMinutes` is true (Wrapped tone).
    static func format(seconds: Double, alwaysMinutes: Bool = false) -> String {
        let safeSeconds = max(0, seconds.isFinite ? seconds : 0)
        if alwaysMinutes {
            let minutes = Int((safeSeconds / 60.0).rounded())
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            return formatter.string(from: NSNumber(value: minutes)) ?? "\(minutes)"
        }
        let totalMinutes = Int((safeSeconds / 60.0).rounded())
        if totalMinutes >= 60 {
            return "\(totalMinutes / 60)h \(String(format: "%02d", totalMinutes % 60))m"
        }
        return "\(totalMinutes)m"
    }
}
