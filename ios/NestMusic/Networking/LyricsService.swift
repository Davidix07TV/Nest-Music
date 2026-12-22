//
//  LyricsService.swift
//  Nest Music
//
//  Fetches time-synced lyrics from LRCLIB (the same primary provider Android
//  uses) and parses LRC timestamps into highlightable lines.
//

import Foundation

enum LyricsService {
    private struct LRCLIBTrack: Decodable {
        let id: Int?
        let trackName: String?
        let artistName: String?
        let duration: Double?
        let plainLyrics: String?
        let syncedLyrics: String?
    }

    private static let titleCleanupPatterns = [
        #"\s*\(.*?(official|video|audio|lyrics|lyric|visualizer|hd|hq|4k|remaster|remix|live|acoustic|version|edit|extended|radio|clean|explicit).*?\)"#,
        #"\s*\[.*?(official|video|audio|lyrics|lyric|visualizer|hd|hq|4k|remaster|remix|live|acoustic|version|edit|extended|radio|clean|explicit).*?\]"#,
        #"\s*\|.*$"#,
        #"\s*-\s*(official|video|audio|lyrics|lyric|visualizer).*$"#,
        #"\s*\(feat\..*?\)"#,
        #"\s*\(ft\..*?\)"#,
        #"\s*feat\..*$"#,
        #"\s*ft\..*$"#
    ]

    private static let artistSeparators = [
        " & ", " and ", ", ", " x ", " X ", " feat. ", " feat ", " ft. ", " ft ", " featuring ", " with "
    ]

    static func fetch(for song: Song) async -> Lyrics? {
        let cleanedTitle = cleanTitle(song.title)
        let primaryArtist = cleanArtist(song.subtitle)
        let duration = song.durationSeconds ?? -1

        var tracks: [LRCLIBTrack] = []
        tracks = await search(trackName: cleanedTitle, artistName: primaryArtist, albumName: song.album?.name)
        if tracks.isEmpty, song.album?.name != nil {
            tracks = await search(trackName: cleanedTitle, artistName: primaryArtist)
        }
        if tracks.isEmpty {
            tracks = await search(trackName: cleanedTitle)
        }
        if tracks.isEmpty {
            tracks = await search(query: "\(primaryArtist) \(cleanedTitle)")
        }
        if tracks.isEmpty {
            tracks = await search(query: cleanedTitle)
        }
        if tracks.isEmpty, cleanedTitle != song.title.trimmed {
            tracks = await search(trackName: song.title.trimmed, artistName: song.subtitle)
        }

        let candidates = tracks.filter { ($0.syncedLyrics?.isEmpty == false) || ($0.plainLyrics?.isEmpty == false) }
        guard let best = bestMatch(from: candidates, duration: duration) else { return nil }

        if let synced = best.syncedLyrics, !synced.trimmed.isEmpty {
            let lines = parseLRC(synced)
            if !lines.isEmpty {
                return Lyrics(lines: lines, provider: "LRCLIB", isSynced: true)
            }
        }
        if let plain = best.plainLyrics, !plain.trimmed.isEmpty {
            let lines = parsePlain(plain)
            if !lines.isEmpty {
                return Lyrics(lines: lines, provider: "LRCLIB", isSynced: false)
            }
        }
        return nil
    }

    private static func search(
        trackName: String? = nil,
        artistName: String? = nil,
        albumName: String? = nil,
        query: String? = nil
    ) async -> [LRCLIBTrack] {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        var items: [URLQueryItem] = []
        if let query { items.append(URLQueryItem(name: "q", value: query)) }
        if let trackName { items.append(URLQueryItem(name: "track_name", value: trackName)) }
        if let artistName { items.append(URLQueryItem(name: "artist_name", value: artistName)) }
        if let albumName { items.append(URLQueryItem(name: "album_name", value: albumName)) }
        components?.queryItems = items
        guard let url = components?.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("Nest Music (com.nestmusic.music)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return []
            }
            return (try? JSONDecoder().decode([LRCLIBTrack].self, from: data)) ?? []
        } catch {
            return []
        }
    }

    private static func bestMatch(from tracks: [LRCLIBTrack], duration: Double) -> LRCLIBTrack? {
        guard !tracks.isEmpty else { return nil }
        let synced = tracks.filter { $0.syncedLyrics?.isEmpty == false }
        let pool = synced.isEmpty ? tracks : synced

        if duration <= 0 {
            return pool.first
        }
        let sorted = pool.sorted { first, second in
            let firstDelta = abs((first.duration ?? 0) - duration)
            let secondDelta = abs((second.duration ?? 0) - duration)
            return firstDelta < secondDelta
        }
        if let close = sorted.first, let trackDuration = close.duration, abs(trackDuration - duration) <= 5 {
            return close
        }
        return sorted.first
    }

    static func cleanTitle(_ title: String) -> String {
        var cleaned = title.trimmed
        for pattern in titleCleanupPatterns {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return cleaned.trimmed
    }

    static func cleanArtist(_ artist: String) -> String {
        var cleaned = artist.trimmed
        for separator in artistSeparators where cleaned.range(of: separator, options: .caseInsensitive) != nil {
            cleaned = cleaned.components(separatedBy: separator).first ?? cleaned
            break
        }
        return cleaned.trimmed
    }

    /// Parse `[mm:ss.xx]` timestamps. Lines can carry several timestamps.
    static func parseLRC(_ raw: String) -> [LyricLine] {
        let pattern = #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        var entries: [(Double, String)] = []
        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let range = NSRange(location: 0, length: (line as NSString).length)
            let matches = regex.matches(in: line, range: range)
            guard !matches.isEmpty else { continue }

            let text = regex.stringByReplacingMatches(in: line, range: range, withTemplate: "")
                .trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }

            for match in matches {
                guard let minutes = doubleGroup(match, 1, in: line),
                      let seconds = doubleGroup(match, 2, in: line) else { continue }
                var fraction = 0.0
                if let fractionText = stringGroup(match, 3, in: line), let value = Double(fractionText) {
                    fraction = value / pow(10.0, Double(fractionText.count))
                }
                let time = minutes * 60 + seconds + fraction
                entries.append((time, text))
            }
        }

        let sorted = entries.sorted { $0.0 < $1.0 }
        return sorted.enumerated().map { index, entry in
            LyricLine(id: index, time: entry.0, text: entry.1)
        }
    }

    private static func parsePlain(_ raw: String) -> [LyricLine] {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.enumerated().map { index, text in
            LyricLine(id: index, time: nil, text: text)
        }
    }

    private static func stringGroup(_ match: NSTextCheckingResult, _ index: Int, in line: String) -> String? {
        guard index < match.numberOfRanges else { return nil }
        let range = match.range(at: index)
        guard range.location != NSNotFound, let swiftRange = Range(range, in: line) else { return nil }
        return String(line[swiftRange])
    }

    private static func doubleGroup(_ match: NSTextCheckingResult, _ index: Int, in line: String) -> Double? {
        guard let text = stringGroup(match, index, in: line) else { return nil }
        return Double(text)
    }
}
