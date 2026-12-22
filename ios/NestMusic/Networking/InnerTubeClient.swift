//
//  InnerTubeClient.swift
//  Nest Music
//
//  Swift client for music.youtube.com's InnerTube endpoints: search, browse
//  (home, album, artist, playlist), next (radio queue) and player (streams).
//

import Foundation

enum InnerTubeError: LocalizedError {
    case invalidResponse
    case notPlayable(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from YouTube Music."
        case .notPlayable(let reason):
            return reason.isEmpty ? "This track is not playable." : reason
        }
    }
}

/// A concrete InnerTube client definition (clientName/version/id/UA), mirroring
/// the Kotlin `YouTubeClient` companion object.
struct YTClient {
    let clientName: String
    let clientVersion: String
    let clientId: String
    let userAgent: String
    let osName: String?
    let osVersion: String?
    let deviceMake: String?
    let deviceModel: String?
    let androidSdkVersion: String?
    let useSignatureTimestamp: Bool
    let isEmbedded: Bool

    static let userAgentWeb = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0"

    /// YouTube Music web client — used for search, browse and next.
    static let webRemix = YTClient(
        clientName: "WEB_REMIX",
        clientVersion: "1.20260114.03.00",
        clientId: "67",
        userAgent: userAgentWeb,
        osName: nil, osVersion: nil, deviceMake: nil, deviceModel: nil, androidSdkVersion: nil,
        useSignatureTimestamp: true,
        isEmbedded: false
    )

    /// iOS client — frequently returns deciphered (direct) audio URLs.
    static let ios = YTClient(
        clientName: "IOS",
        clientVersion: "21.03.1",
        clientId: "5",
        userAgent: "com.google.ios.youtube/21.03.1 (iPhone16,2; U; CPU iOS 18_2 like Mac OS X;)",
        osName: nil,
        osVersion: "18.2.22C152",
        deviceMake: nil, deviceModel: nil, androidSdkVersion: nil,
        useSignatureTimestamp: false,
        isEmbedded: false
    )

    /// Android VR client — no auth required, good fallback for playback.
    static let androidVR = YTClient(
        clientName: "ANDROID_VR",
        clientVersion: "1.61.48",
        clientId: "28",
        userAgent: "com.google.android.apps.youtube.vr.oculus/1.61.48 (Linux; U; Android 12; en_US; Oculus Quest 3; Build/SQ3A.220605.009.A1; Cronet/132.0.6808.3)",
        osName: "Android",
        osVersion: "12",
        deviceMake: "Oculus",
        deviceModel: "Quest 3",
        androidSdkVersion: "32",
        useSignatureTimestamp: false,
        isEmbedded: false
    )
}

final class InnerTubeClient {
    static let shared = InnerTubeClient()

    private let baseURL = URL(string: "https://music.youtube.com/youtubei/v1/")!
    private let session: URLSession

    private let jsonEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = []
        return encoder
    }()

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.httpAdditionalHeaders = ["User-Agent": YTClient.userAgentWeb]
        session = URLSession(configuration: config)
    }

    // MARK: - Encodable context (player/search)

    private func context(for client: YTClient, visitorData: String?, videoId: String? = nil) -> InnerTubeContext {
        let thirdParty: InnerTubeContext.ThirdParty? = client.isEmbedded
            ? InnerTubeContext.ThirdParty(embedUrl: "https://www.youtube.com/watch?v=\(videoId ?? "")")
            : nil

        return InnerTubeContext(
            client: .init(
                clientName: client.clientName,
                clientVersion: client.clientVersion,
                userAgent: nil,
                osName: client.osName,
                osVersion: client.osVersion,
                deviceMake: client.deviceMake,
                deviceModel: client.deviceModel,
                androidSdkVersion: client.androidSdkVersion,
                gl: Locale.current.region?.identifier ?? "US",
                hl: Locale.current.language.languageCode?.identifier ?? "en",
                visitorData: visitorData
            ),
            thirdParty: thirdParty,
            request: .init(useSsl: true),
            user: .init(lockedSafetyMode: false, onBehalfOfUser: nil)
        )
    }

    private func contextDictionary(for client: YTClient, visitorData: String? = nil, videoId: String? = nil) -> [String: Any] {
        var clientDict: [String: Any] = [
            "clientName": client.clientName,
            "clientVersion": client.clientVersion,
            "gl": Locale.current.region?.identifier ?? "US",
            "hl": Locale.current.language.languageCode?.identifier ?? "en"
        ]
        if let osName = client.osName { clientDict["osName"] = osName }
        if let osVersion = client.osVersion { clientDict["osVersion"] = osVersion }
        if let deviceMake = client.deviceMake { clientDict["deviceMake"] = deviceMake }
        if let deviceModel = client.deviceModel { clientDict["deviceModel"] = deviceModel }
        if let sdk = client.androidSdkVersion { clientDict["androidSdkVersion"] = sdk }
        if let visitorData { clientDict["visitorData"] = visitorData }

        var context: [String: Any] = [
            "client": clientDict,
            "request": ["useSsl": true],
            "user": ["lockedSafetyMode": false]
        ]
        if client.isEmbedded {
            context["thirdParty"] = ["embedUrl": "https://www.youtube.com/watch?v=\(videoId ?? "")"]
        }
        return context
    }

    // MARK: - HTTP plumbing

    private func postData(_ path: String, client: YTClient, body: Data) async throws -> Data {
        let url = baseURL.appendingPathComponent(path)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("1", forHTTPHeaderField: "X-Goog-Api-Format-Version")
        request.setValue(client.clientId, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(client.clientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")
        request.setValue("https://music.youtube.com", forHTTPHeaderField: "X-Origin")
        request.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        request.setValue(client.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw InnerTubeError.invalidResponse
        }
        return data
    }

    private func post<T: Decodable>(_ path: String, client: YTClient, body: Data) async throws -> T {
        let data = try await postData(path, client: client, body: body)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func postJSON(_ path: String, client: YTClient, body: [String: Any]) async throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: body)
        let responseData = try await postData(path, client: client, body: data)
        guard let object = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw InnerTubeError.invalidResponse
        }
        return object
    }

    private func browseJSON(browseId: String? = nil, params: String? = nil, continuation: String? = nil, client: YTClient = .webRemix) async throws -> [String: Any] {
        var body: [String: Any] = ["context": contextDictionary(for: client)]
        if let browseId { body["browseId"] = browseId }
        if let params { body["params"] = params }
        if let continuation { body["continuation"] = continuation }
        return try await postJSON("browse", client: client, body: body)
    }

    // MARK: - Search

    /// Perform a music search, returning mixed results (songs/artists/albums/playlists).
    func search(query: String) async throws -> [SearchItem] {
        let body = SearchBody(
            context: context(for: .webRemix, visitorData: nil),
            query: query,
            params: nil
        )
        let data = try await postData("search", client: .webRemix, body: try jsonEncoder.encode(body))
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InnerTubeError.invalidResponse
        }
        return Self.parseSearchItems(from: json)
    }

    /// Fetch search suggestions for a prefix (used by the search field).
    func searchSuggestions(query: String) async throws -> [String] {
        struct SuggestionBody: Encodable {
            let context: InnerTubeContext
            let input: String
        }
        let body = SuggestionBody(context: context(for: .webRemix, visitorData: nil), input: query)
        let data = try await postData(
            "music/get_search_suggestions",
            client: .webRemix,
            body: try jsonEncoder.encode(body)
        )
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        return Self.parseSuggestions(from: json)
    }

    // MARK: - Home

    func homePage(params: String? = nil) async throws -> HomePage {
        let json = try await browseJSON(browseId: "FEmusic_home", params: params)
        var page = Self.parseHome(from: json)
        if page.shelves.isEmpty && params != nil {
            // A chip can expire; fall back to the unfiltered home feed.
            let fallback = try await browseJSON(browseId: "FEmusic_home")
            page = Self.parseHome(from: fallback)
        }
        return page
    }

    func homeShelves() async throws -> [HomeShelf] {
        try await homePage().shelves
    }

    // MARK: - Album / Artist / Playlist

    func albumDetail(browseId: String) async throws -> AlbumDetail {
        let first = try await browseJSON(browseId: browseId)
        var header = Self.parseHeader(from: first) ?? ParsedHeader()
        var songs = Self.parseSongs(from: first)
        var continuationToken: String?

        if songs.count < 5, let playlistId = Self.findPlaylistId(in: first) {
            let secondResponse = try? await browseJSON(browseId: "VL\(playlistId)")
            if let second = secondResponse {
                if let secondHeader = Self.parseHeader(from: second), header.title == nil {
                    header = secondHeader
                }
                let secondSongs = Self.parseSongs(from: second)
                if secondSongs.count >= songs.count {
                    songs = secondSongs
                    continuationToken = Self.findContinuationToken(in: second)
                }
            }
        }
        if continuationToken == nil {
            continuationToken = Self.findContinuationToken(in: first)
        }
        songs = try await loadMoreSongs(into: songs, continuation: continuationToken)

        if let firstArtist = songs.first?.artists.first, header.artists.isEmpty {
            header.artists = [firstArtist]
        }
        let album = Album(
            browseId: browseId,
            title: header.title ?? songs.first?.album?.name ?? "Album",
            artist: header.artists.map(\.name).joined(separator: ", ").nilIfEmpty ?? songs.first?.subtitle,
            thumbnail: header.thumbnail ?? songs.first?.thumbnail,
            year: header.year
        )
        return AlbumDetail(
            album: album,
            artists: header.artists,
            songs: songs,
            descriptionText: header.descriptionText
        )
    }

    func playlistDetail(id: String) async throws -> PlaylistDetail {
        let cleanId = Self.normalizedPlaylistId(id)
        var json: [String: Any]
        do {
            json = try await browseJSON(browseId: "VL\(cleanId)")
        } catch {
            json = try await browseJSON(browseId: cleanId)
        }
        let header = Self.parseHeader(from: json) ?? ParsedHeader()
        var songs = Self.parseSongs(from: json)
        songs = try await loadMoreSongs(into: songs, continuation: Self.findContinuationToken(in: json))

        let playlist = Playlist(
            browseId: cleanId,
            title: header.title ?? "Playlist",
            subtitle: header.author ?? header.subtitle,
            thumbnail: header.thumbnail ?? songs.first?.thumbnail,
            author: header.author,
            descriptionText: header.descriptionText
        )
        return PlaylistDetail(playlist: playlist, songs: songs)
    }

    func artistDetail(browseId: String) async throws -> ArtistDetail {
        let json = try await browseJSON(browseId: browseId)
        let header = Self.parseHeader(from: json) ?? ParsedHeader()

        var topSongs = Self.parseSongs(from: json)
        let carousels = Self.collectDictionaries(in: json, key: "musicCarouselShelfRenderer", limit: 80)
        var albums: [Album] = []
        var singles: [Album] = []
        var playlists: [Playlist] = []
        var similar: [Artist] = []
        var extraSongs: [Song] = []
        var albumSeen = Set<String>()
        var playlistSeen = Set<String>()
        var artistSeen = Set<String>()
        var extraSeen = Set<String>()

        for carousel in carousels {
            let shelfTitle = Self.textValue(Self.dict(Self.dict(carousel["header"])?["musicCarouselShelfBasicHeaderRenderer"])?["title"])?.lowercased() ?? ""
            for content in Self.dictArray(carousel["contents"]) {
                guard let twoRow = Self.dict(content["musicTwoRowItemRenderer"]),
                      let item = Self.homeItem(fromTwoRow: twoRow) else { continue }
                switch item {
                case .album(let album):
                    if albumSeen.insert(album.browseId).inserted {
                        if shelfTitle.contains("single") || shelfTitle.contains("ep") {
                            singles.append(album)
                        } else {
                            albums.append(album)
                        }
                    }
                case .playlist(let playlist):
                    if playlistSeen.insert(playlist.browseId).inserted {
                        playlists.append(playlist)
                    }
                case .artist(let artist):
                    if artistSeen.insert(artist.browseId).inserted {
                        similar.append(artist)
                    }
                case .song(let song):
                    if extraSeen.insert(song.videoId).inserted {
                        extraSongs.append(song)
                    }
                }
            }
        }
        if topSongs.isEmpty {
            topSongs = extraSongs
        }
        let artist = Artist(
            browseId: browseId,
            name: header.title ?? "Artist",
            thumbnail: header.thumbnail ?? topSongs.first?.thumbnail
        )
        return ArtistDetail(
            artist: artist,
            descriptionText: header.descriptionText ?? header.subtitle,
            topSongs: topSongs,
            albums: albums,
            singles: singles,
            playlists: playlists,
            similarArtists: similar
        )
    }

    private func loadMoreSongs(into initial: [Song], continuation: String?) async throws -> [Song] {
        var songs = initial
        var seen = Set(songs.map(\.videoId))
        var token = continuation
        var pages = 0
        while let currentToken = token, pages < 4 {
            pages += 1
            guard let json = try? await browseJSON(continuation: currentToken) else { break }
            let more = Self.parseSongs(from: json)
            var added = 0
            for song in more where seen.insert(song.videoId).inserted {
                songs.append(song)
                added += 1
            }
            let nextToken = Self.findContinuationToken(in: json)
            if added == 0 || nextToken == currentToken {
                break
            }
            token = nextToken
        }
        return songs
    }

    // MARK: - Next (radio queue)

    func next(videoId: String) async throws -> [Song] {
        let first = try await nextJSON(videoId: videoId, playlistId: nil)
        var songs = Self.parsePlaylistPanelSongs(from: first)
        var seen = Set(songs.map(\.videoId))

        if let autoEndpoint = Self.findAutomixEndpoint(in: first),
           let playlistId = autoEndpoint["playlistId"] as? String,
           !playlistId.isEmpty {
            let moreResponse = try? await nextJSON(videoId: nil, playlistId: playlistId)
            if let more = moreResponse {
                for song in Self.parsePlaylistPanelSongs(from: more) where seen.insert(song.videoId).inserted {
                    songs.append(song)
                }
            }
        }
        return songs.filter { $0.videoId != videoId }
    }

    private func nextJSON(videoId: String?, playlistId: String?) async throws -> [String: Any] {
        var body: [String: Any] = ["context": contextDictionary(for: .webRemix)]
        if let videoId { body["videoId"] = videoId }
        if let playlistId { body["playlistId"] = playlistId }
        return try await postJSON("next", client: .webRemix, body: body)
    }

    // MARK: - Player (stream resolution)

    /// Resolve a playable audio stream URL for `videoId`, trying multiple clients in order.
    func streamURL(for videoId: String) async throws -> URL {
        let clients: [YTClient] = [.ios, .androidVR, .webRemix]
        var lastError: Error = InnerTubeError.notPlayable("")

        for client in clients {
            do {
                let response = try await player(videoId: videoId, client: client)
                if response.playabilityStatus.status != "OK" {
                    lastError = InnerTubeError.notPlayable(response.playabilityStatus.reason ?? "")
                    continue
                }
                if let url = Self.bestAudioURL(from: response.streamingData) {
                    return url
                }
                lastError = InnerTubeError.notPlayable("No audio stream found.")
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func player(videoId: String, client: YTClient) async throws -> PlayerResponse {
        var signatureTimestamp: Int?
        if client.useSignatureTimestamp {
            signatureTimestamp = try? await Self.signatureTimestamp()
        }
        let body = PlayerBody(
            context: context(for: client, visitorData: nil, videoId: videoId),
            videoId: videoId,
            playlistId: nil,
            playbackContext: signatureTimestamp.map {
                .init(contentPlaybackContext: .init(signatureTimestamp: $0))
            },
            serviceIntegrityDimensions: nil,
            contentCheckOk: true,
            racyCheckOk: true
        )
        return try await post("player", client: client, body: try jsonEncoder.encode(body))
    }

    /// Prefer native AAC/M4A for AVPlayer, then the highest bitrate audio format with a direct URL.
    private static func bestAudioURL(from streamingData: PlayerResponse.StreamingData?) -> URL? {
        guard let streamingData else { return nil }
        let candidates = (streamingData.adaptiveFormats ?? []) + (streamingData.formats ?? [])
        let audio = candidates
            .compactMap { format -> (Int, Int, URL)? in
                let mime = (format.mimeType ?? "").lowercased()
                guard mime.contains("audio") || format.audioQuality != nil,
                      let urlString = format.url,
                      let url = URL(string: urlString) else { return nil }
                let nativeRank = mime.contains("mp4") ? 2 : (mime.contains("m4a") || mime.contains("aac") ? 1 : 0)
                let bitrate = format.averageBitrate ?? format.bitrate ?? 0
                return (nativeRank, bitrate, url)
            }
            .sorted { first, second in
                if first.0 != second.0 { return first.0 > second.0 }
                return first.1 > second.1
            }
        return audio.first?.2
    }

    /// Extract the current `sts` (signature timestamp) from music.youtube.com/sw.js_data.
    private static func signatureTimestamp() async throws -> Int {
        let url = URL(string: "https://music.youtube.com/sw.js_data")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let text = String(decoding: data, as: UTF8.self)
        if let range = text.range(of: #"\"?sts\"?\s*:\s*\d+"#, options: .regularExpression) {
            let digits = text[range].filter(\.isNumber)
            if let value = Int(digits) { return value }
        }
        return 0
    }
}

// MARK: - Dynamic JSON helpers

private struct ParsedHeader {
    var title: String?
    var artists: [ArtistRef] = []
    var author: String?
    var subtitle: String?
    var descriptionText: String?
    var thumbnail: String?
    var year: Int?
}

private extension InnerTubeClient {
    // MARK: Primitive accessors

    static func dict(_ value: Any?) -> [String: Any]? {
        if let value = value as? [String: Any] { return value }
        if let value = value as? NSDictionary { return value as? [String: Any] }
        return nil
    }

    static func dictArray(_ value: Any?) -> [[String: Any]] {
        if let array = value as? [[String: Any]] { return array }
        if let array = value as? [Any] { return array.compactMap { $0 as? [String: Any] } }
        return []
    }

    static func runs(_ value: Any?) -> [[String: Any]] {
        guard let d = dict(value) else { return [] }
        return dictArray(d["runs"])
    }

    static func textValue(_ value: Any?) -> String? {
        if let string = value as? String { return string }
        guard let d = dict(value) else { return nil }
        if let simple = d["simpleText"] as? String { return simple }
        if let content = d["content"] as? String { return content }
        let runList = dictArray(d["runs"])
        if !runList.isEmpty {
            return runList.compactMap { $0["text"] as? String }.joined()
        }
        return nil
    }

    /// Collect every dictionary stored under `key` anywhere in the response tree.
    static func collectDictionaries(
        in value: Any,
        key: String,
        depth: Int = 0,
        limit: Int = 200,
        into result: inout [[String: Any]]
    ) {
        if depth > 36 || result.count >= limit { return }
        if let d = value as? [String: Any] {
            if let hit = d[key] as? [String: Any] {
                result.append(hit)
                if result.count >= limit { return }
            }
            for (_, child) in d {
                collectDictionaries(in: child, key: key, depth: depth + 1, limit: limit, into: &result)
                if result.count >= limit { return }
            }
        } else if let array = value as? [Any] {
            for child in array {
                collectDictionaries(in: child, key: key, depth: depth + 1, limit: limit, into: &result)
                if result.count >= limit { return }
            }
        }
    }

    static func collectDictionaries(in value: Any, key: String, limit: Int = 200) -> [[String: Any]] {
        var result: [[String: Any]] = []
        collectDictionaries(in: value, key: key, depth: 0, limit: limit, into: &result)
        return result
    }

    // MARK: Endpoints and thumbnails

    static func browseEndpoint(of run: [String: Any]) -> [String: Any]? {
        dict(dict(run["navigationEndpoint"])?["browseEndpoint"])
    }

    static func pageType(ofBrowse browse: [String: Any]?) -> String? {
        dict(dict(browse?["browseEndpointContextSupportedConfigs"])?["browseEndpointContextMusicConfig"])?["pageType"] as? String
    }

    static func normalizedPlaylistId(_ raw: String) -> String {
        if raw.hasPrefix("VL") { return String(raw.dropFirst(2)) }
        return raw
    }

    /// Find the largest thumbnail URL inside a renderer fragment.
    static func findThumbnailURL(in value: Any?, depth: Int = 0) -> String? {
        guard depth < 10, let value else { return nil }
        if let d = value as? [String: Any] {
            if let thumbs = d["thumbnails"] as? [Any] {
                let dicts = thumbs.compactMap { $0 as? [String: Any] }
                let sorted = dicts.sorted { first, second in
                    let fw = (first["width"] as? NSNumber)?.doubleValue ?? 0
                    let sw = (second["width"] as? NSNumber)?.doubleValue ?? 0
                    return fw < sw
                }
                if let url = sorted.last?["url"] as? String, !url.isEmpty { return url }
                if let url = dicts.last?["url"] as? String, !url.isEmpty { return url }
            }
            let skipped: Set<String> = [
                "avatar", "avatars", "facepile", "avatarStackViewModel", "subscriptionButton",
                "subscriptionButton2", "menu", "menuRenderer", "description", "badges"
            ]
            for (key, child) in d where !skipped.contains(key) {
                if let url = findThumbnailURL(in: child, depth: depth + 1) { return url }
            }
        } else if let array = value as? [Any] {
            for child in array {
                if let url = findThumbnailURL(in: child, depth: depth + 1) { return url }
            }
        }
        return nil
    }

    static func thumbnailURL(from renderer: [String: Any]) -> String? {
        for key in ["thumbnailRenderer", "thumbnail", "croppedSquareThumbnailRenderer", "musicThumbnailRenderer"] {
            if let child = renderer[key], let url = findThumbnailURL(in: child) {
                return url
            }
        }
        return findThumbnailURL(in: renderer)
    }

    // MARK: Song parsing

    static func isDurationText(_ text: String) -> Bool {
        let value = text.trimmed
        return value.range(of: #"^\d{1,2}:\d{2}(:\d{2})?$"#, options: .regularExpression) != nil
    }

    static func splitSegments(_ runs: [[String: Any]]) -> [[[String: Any]]] {
        var segments: [[[String: Any]]] = []
        var current: [[String: Any]] = []
        for run in runs {
            let text = (run["text"] as? String)?.trimmed ?? ""
            if text == "•" || text == "·" || text == "|" {
                segments.append(current)
                current = []
            } else {
                current.append(run)
            }
        }
        segments.append(current)
        return segments
    }

    static func artists(from runs: [[String: Any]]) -> [ArtistRef] {
        let segments = splitSegments(runs)
        guard let first = segments.first else { return [] }
        var result: [ArtistRef] = []
        for run in first {
            let name = (run["text"] as? String)?.trimmed ?? ""
            guard !name.isEmpty else { continue }
            let browse = browseEndpoint(of: run)
            result.append(ArtistRef(name: name, browseId: browse?["browseId"] as? String))
        }
        if result.isEmpty, let fallback = textValue(["runs": first])?.trimmed.nilIfEmpty {
            return [ArtistRef(name: fallback, browseId: nil)]
        }
        return result
    }

    static func albumRef(from runs: [[String: Any]]) -> AlbumRef? {
        for run in runs {
            let browse = browseEndpoint(of: run)
            let type = pageType(ofBrowse: browse)
            guard type == "MUSIC_PAGE_TYPE_ALBUM" || type == "MUSIC_PAGE_TYPE_AUDIOBOOK",
                  let id = browse?["browseId"] as? String else { continue }
            let name = (run["text"] as? String)?.trimmed ?? ""
            if !name.isEmpty {
                return AlbumRef(name: name, browseId: id)
            }
        }
        return nil
    }

    static func isExplicit(_ renderer: [String: Any]) -> Bool {
        dictArray(renderer["badges"]).contains { badge in
            dict(dict(badge["musicInlineBadgeRenderer"])?["icon"])?["iconType"] as? String == "MUSIC_EXPLICIT_BADGE"
        }
    }

    static func song(fromRenderer r: [String: Any]) -> Song? {
        let navigation = dict(r["navigationEndpoint"])
        let browse = dict(navigation?["browseEndpoint"])
        let itemType = pageType(ofBrowse: browse)

        let nonSongTypes: Set<String> = [
            "MUSIC_PAGE_TYPE_ARTIST", "MUSIC_PAGE_TYPE_LIBRARY_ARTIST",
            "MUSIC_PAGE_TYPE_ALBUM", "MUSIC_PAGE_TYPE_AUDIOBOOK",
            "MUSIC_PAGE_TYPE_PLAYLIST", "MUSIC_PAGE_TYPE_USER_CHANNEL",
            "MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE", "MUSIC_PAGE_TYPE_NON_MUSIC_AUDIO_TRACK_PAGE"
        ]
        if let itemType, nonSongTypes.contains(itemType) { return nil }

        let overlayVideoId = dict(
            dict(
                dict(dict(r["overlay"])?["musicItemThumbnailOverlayRenderer"])?["content"]
            )?["musicPlayButtonRenderer"]
        ).flatMap { dict($0["playNavigationEndpoint"]) }
            .flatMap { dict($0["watchEndpoint"])?["videoId"] as? String }

        let videoId = (dict(r["playlistItemData"])?["videoId"] as? String)
            ?? (dict(navigation?["watchEndpoint"])?["videoId"] as? String)
            ?? overlayVideoId
            ?? (r["videoId"] as? String)
        guard let videoId, !videoId.isEmpty else { return nil }

        let columns = dictArray(r["flexColumns"])
        let titleColumn = dict(dict(columns.first)?["musicResponsiveListItemFlexColumnRenderer"])
        let title = textValue(titleColumn?["text"])?.trimmed ?? ""
        let subtitleColumn = columns.count > 1
            ? dict(dict(columns[1])?["musicResponsiveListItemFlexColumnRenderer"])
            : nil
        let subtitleRuns = runs(subtitleColumn?["text"])

        var artistList = artists(from: subtitleRuns)

        // Some playlist rows use a separate third column for the album.
        let thirdColumn = columns.count > 2
            ? dict(dict(columns[2])?["musicResponsiveListItemFlexColumnRenderer"])
            : nil
        let thirdRuns = runs(thirdColumn?["text"])
        let album = albumRef(from: subtitleRuns) ?? albumRef(from: thirdRuns)
        if artistList.isEmpty, let album {
            // Avoid showing the album as the artist.
            if let firstThird = thirdRuns.first, (firstThird["text"] as? String)?.trimmed != album.name {
                artistList = artists(from: thirdRuns)
            }
        }

        var durationText: String?
        if let fixedColumn = dict(dict(dictArray(r["fixedColumns"]).first)?["musicResponsiveListItemFlexColumnRenderer"]) {
            let candidate = textValue(fixedColumn["text"])?.trimmed ?? ""
            if isDurationText(candidate) { durationText = candidate }
        }
        if durationText == nil {
            if let lastRun = subtitleRuns.last, let text = (lastRun["text"] as? String)?.trimmed, isDurationText(text) {
                durationText = text
            } else if let lastThird = thirdRuns.last, let text = (lastThird["text"] as? String)?.trimmed, isDurationText(text) {
                durationText = text
            }
        }

        return Song(
            videoId: videoId,
            title: title.isEmpty ? "Unknown" : title,
            artists: artistList,
            album: album,
            durationText: durationText,
            thumbnail: thumbnailURL(from: r) ?? findThumbnailURL(in: r["thumbnail"]),
            isExplicit: isExplicit(r)
        )
    }

    static func artist(fromRenderer r: [String: Any]) -> Artist? {
        let browse = dict(dict(r["navigationEndpoint"])?["browseEndpoint"])
        let itemType = pageType(ofBrowse: browse)
        let isArtist = itemType == "MUSIC_PAGE_TYPE_ARTIST" || itemType == "MUSIC_PAGE_TYPE_LIBRARY_ARTIST"
            || (itemType == nil && ((browse?["browseId"] as? String)?.hasPrefix("UC") == true))
        guard isArtist, let browseId = browse?["browseId"] as? String else { return nil }
        let columns = dictArray(r["flexColumns"])
        let titleColumn = dict(dict(columns.first)?["musicResponsiveListItemFlexColumnRenderer"])
        let name = textValue(titleColumn?["text"])?.trimmed ?? ""
        return Artist(browseId: browseId, name: name.isEmpty ? "Unknown" : name, thumbnail: thumbnailURL(from: r))
    }

    static func album(fromRenderer r: [String: Any]) -> Album? {
        let browse = dict(dict(r["navigationEndpoint"])?["browseEndpoint"])
        let itemType = pageType(ofBrowse: browse)
        let isAlbum = itemType == "MUSIC_PAGE_TYPE_ALBUM" || itemType == "MUSIC_PAGE_TYPE_AUDIOBOOK"
            || (itemType == nil && ((browse?["browseId"] as? String)?.hasPrefix("MPRE") == true))
        guard isAlbum, let browseId = browse?["browseId"] as? String else { return nil }
        let columns = dictArray(r["flexColumns"])
        let titleColumn = dict(dict(columns.first)?["musicResponsiveListItemFlexColumnRenderer"])
        let title = textValue(titleColumn?["text"])?.trimmed ?? ""
        let subtitleColumn = columns.count > 1
            ? dict(dict(columns[1])?["musicResponsiveListItemFlexColumnRenderer"])
            : nil
        let subtitle = textValue(subtitleColumn?["text"])?.trimmed.nilIfEmpty
        return Album(
            browseId: browseId,
            title: title.isEmpty ? "Unknown" : title,
            artist: subtitle,
            thumbnail: thumbnailURL(from: r)
        )
    }

    static func playlist(fromRenderer r: [String: Any]) -> Playlist? {
        let browse = dict(dict(r["navigationEndpoint"])?["browseEndpoint"])
        let itemType = pageType(ofBrowse: browse)
        guard let rawId = browse?["browseId"] as? String else { return nil }
        let isPlaylist = itemType == "MUSIC_PAGE_TYPE_PLAYLIST" || rawId.hasPrefix("VL")
            || itemType == "MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE"
        guard isPlaylist else { return nil }
        let columns = dictArray(r["flexColumns"])
        let titleColumn = dict(dict(columns.first)?["musicResponsiveListItemFlexColumnRenderer"])
        let title = textValue(titleColumn?["text"])?.trimmed ?? ""
        let subtitleColumn = columns.count > 1
            ? dict(dict(columns[1])?["musicResponsiveListItemFlexColumnRenderer"])
            : nil
        let subtitle = textValue(subtitleColumn?["text"])?.trimmed.nilIfEmpty
        return Playlist(
            browseId: normalizedPlaylistId(rawId),
            title: title.isEmpty ? "Unknown" : title,
            subtitle: subtitle,
            thumbnail: thumbnailURL(from: r)
        )
    }

    static func searchItem(fromRenderer r: [String: Any]) -> SearchItem? {
        if let song = song(fromRenderer: r) { return .song(song) }
        if let artist = artist(fromRenderer: r) { return .artist(artist) }
        if let album = album(fromRenderer: r) { return .album(album) }
        if let playlist = playlist(fromRenderer: r) { return .playlist(playlist) }
        return nil
    }

    // MARK: Search

    static func parseSearchItems(from json: [String: Any]) -> [SearchItem] {
        let renderers = collectDictionaries(in: json, key: "musicResponsiveListItemRenderer", limit: 150)
        var seen = Set<String>()
        var items: [SearchItem] = []
        for renderer in renderers {
            guard let item = searchItem(fromRenderer: renderer) else { continue }
            if seen.insert(item.id).inserted {
                items.append(item)
            }
        }
        return items
    }

    static func parseSuggestions(from json: [String: Any]) -> [String] {
        let renderers = collectDictionaries(in: json, key: "searchSuggestionRenderer", limit: 40)
        var seen = Set<String>()
        var result: [String] = []
        for renderer in renderers {
            let suggestion = dict(renderer["suggestion"])
            let text = runs(suggestion?["runs"]).compactMap { $0["text"] as? String }.joined().trimmed
            if !text.isEmpty, seen.insert(text).inserted {
                result.append(text)
            }
        }
        return result
    }

    // MARK: Home

    static func parseChips(from sectionList: [String: Any]) -> [HomeChip] {
        let chipCloud = dict(dict(sectionList["header"])?["chipCloudRenderer"])
        let chips = dictArray(chipCloud?["chips"])
        var result: [HomeChip] = []
        for (index, chip) in chips.enumerated() {
            guard let renderer = dict(chip["chipCloudChipRenderer"]) else { continue }
            let title = textValue(renderer["text"])?.trimmed ?? ""
            guard !title.isEmpty else { continue }
            let endpoint = dict(renderer["navigationEndpoint"])
            let browse = dict(endpoint?["browseEndpoint"])
            let params = browse?["params"] as? String
            let browseId = (browse?["browseId"] as? String) ?? "FEmusic_home"
            result.append(HomeChip(id: "chip:\(index):\(title)", title: title, browseId: browseId, params: params))
        }
        return result
    }

    static func homeItem(fromTwoRow r: [String: Any]) -> HomeItem? {
        let title = textValue(r["title"])?.trimmed ?? ""
        guard !title.isEmpty else { return nil }
        let subtitleRuns = runs(r["subtitle"])
        let subtitle = textValue(r["subtitle"])?.trimmed.nilIfEmpty
        let thumbnail = findThumbnailURL(in: r["thumbnailRenderer"])
            ?? findThumbnailURL(in: r["thumbnail"])
            ?? thumbnailURL(from: r)
        let navigation = dict(r["navigationEndpoint"])

        if let watch = dict(navigation?["watchEndpoint"]), let videoId = watch["videoId"] as? String, !videoId.isEmpty {
            let artistList = artists(from: subtitleRuns)
            let duration = subtitleRuns.last.flatMap { $0["text"] as? String }.flatMap { isDurationText($0) ? $0.trimmed : nil }
            return .song(Song(
                videoId: videoId,
                title: title,
                artists: artistList,
                album: albumRef(from: subtitleRuns),
                durationText: duration,
                thumbnail: thumbnail,
                isExplicit: isExplicit(r)
            ))
        }

        let browse = dict(navigation?["browseEndpoint"])
        guard let browseId = browse?["browseId"] as? String, !browseId.isEmpty else { return nil }
        let itemType = pageType(ofBrowse: browse)

        if itemType == "MUSIC_PAGE_TYPE_ARTIST" || itemType == "MUSIC_PAGE_TYPE_LIBRARY_ARTIST" || browseId.hasPrefix("UC") || browseId.hasPrefix("MPLA") {
            return .artist(Artist(browseId: browseId, name: title, thumbnail: thumbnail))
        }
        if itemType == "MUSIC_PAGE_TYPE_ALBUM" || itemType == "MUSIC_PAGE_TYPE_AUDIOBOOK" || browseId.hasPrefix("MPRE") {
            return .album(Album(browseId: browseId, title: title, artist: subtitle, thumbnail: thumbnail))
        }
        if itemType == "MUSIC_PAGE_TYPE_PLAYLIST" || itemType == "MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE" || browseId.hasPrefix("VL") {
            return .playlist(Playlist(
                browseId: normalizedPlaylistId(browseId),
                title: title,
                subtitle: subtitle,
                thumbnail: thumbnail
            ))
        }
        return nil
    }

    static func parseHome(from json: [String: Any]) -> HomePage {
        let sectionList = collectDictionaries(in: json, key: "sectionListRenderer", limit: 1).first ?? [:]
        let chips = parseChips(from: sectionList)
        var shelves: [HomeShelf] = []

        for (index, section) in dictArray(sectionList["contents"]).enumerated() {
            if let carousel = dict(section["musicCarouselShelfRenderer"]) {
                let header = dict(dict(carousel["header"])?["musicCarouselShelfBasicHeaderRenderer"])
                let title = textValue(header?["title"])?.trimmed.nilIfEmpty
                var seen = Set<String>()
                var items: [HomeItem] = []
                for content in dictArray(carousel["contents"]) {
                    let item: HomeItem?
                    if let twoRow = dict(content["musicTwoRowItemRenderer"]) {
                        item = homeItem(fromTwoRow: twoRow)
                    } else if let responsive = dict(content["musicResponsiveListItemRenderer"]) {
                        item = searchItem(fromRenderer: responsive).flatMap(homeItem(fromSearchItem:))
                    } else {
                        item = nil
                    }
                    if let item, seen.insert(item.id).inserted {
                        items.append(item)
                    }
                }
                if !items.isEmpty {
                    shelves.append(HomeShelf(id: "carousel:\(index):\(title ?? "")", title: title, items: items))
                }
            } else if let shelf = dict(section["musicShelfRenderer"]) {
                let title = textValue(shelf["title"])?.trimmed.nilIfEmpty
                var seen = Set<String>()
                var items: [HomeItem] = []
                for content in dictArray(shelf["contents"]) {
                    guard let responsive = dict(content["musicResponsiveListItemRenderer"]),
                          let searchItem = searchItem(fromRenderer: responsive).flatMap(homeItem(fromSearchItem:)) else { continue }
                    if seen.insert(searchItem.id).inserted {
                        items.append(searchItem)
                    }
                }
                if !items.isEmpty {
                    shelves.append(HomeShelf(id: "shelf:\(index):\(title ?? "")", title: title, items: items))
                }
            }
        }
        return HomePage(shelves: shelves, chips: chips)
    }

    static func homeItem(fromSearchItem item: SearchItem) -> HomeItem {
        switch item {
        case .song(let song): return .song(song)
        case .artist(let artist): return .artist(artist)
        case .album(let album): return .album(album)
        case .playlist(let playlist): return .playlist(playlist)
        }
    }

    // MARK: Browse detail parsing

    static func parseHeader(from json: [String: Any]) -> ParsedHeader? {
        if let renderer = collectDictionaries(in: json, key: "musicResponsiveHeaderRenderer", limit: 1).first {
            return parseResponsiveHeader(renderer)
        }
        if let renderer = collectDictionaries(in: json, key: "musicImmersiveHeaderRenderer", limit: 1).first {
            return parseImmersiveHeader(renderer)
        }
        if let renderer = collectDictionaries(in: json, key: "musicVisualHeaderRenderer", limit: 1).first {
            var header = ParsedHeader()
            header.title = textValue(renderer["title"])?.trimmed.nilIfEmpty
            header.thumbnail = findThumbnailURL(in: renderer["foregroundThumbnail"])
                ?? findThumbnailURL(in: renderer["thumbnail"])
                ?? thumbnailURL(from: renderer)
            return header
        }
        if let renderer = collectDictionaries(in: json, key: "musicDetailHeaderRenderer", limit: 1).first {
            return parseDetailHeader(renderer)
        }
        if let renderer = collectDictionaries(in: json, key: "musicHeaderRenderer", limit: 1).first {
            return parseDetailHeader(renderer)
        }
        return nil
    }

    static func parseResponsiveHeader(_ h: [String: Any]) -> ParsedHeader {
        var header = ParsedHeader()
        header.title = textValue(h["title"])?.trimmed.nilIfEmpty
        header.thumbnail = findThumbnailURL(in: h["thumbnail"]) ?? findThumbnailURL(in: h["foregroundThumbnail"])
        let strapline = runs(h["straplineTextOne"])
        let subtitle = runs(h["subtitle"])
        let secondSubtitle = runs(h["secondSubtitle"])

        let evenStrapline = strapline.enumerated().compactMap { $0.offset % 2 == 0 ? $0.element : nil }
        let artistRuns = evenStrapline.filter {
            pageType(ofBrowse: browseEndpoint(of: $0))?.contains("ARTIST") == true
        }
        let chosenRuns = artistRuns.isEmpty
            ? evenStrapline.filter { browseEndpoint(of: $0)?["browseId"] != nil }
            : artistRuns
        header.artists = chosenRuns.compactMap { run in
            guard let name = (run["text"] as? String)?.trimmed.nilIfEmpty else { return nil }
            return ArtistRef(name: name, browseId: browseEndpoint(of: run)?["browseId"] as? String)
        }
        if header.author == nil, let firstStrapline = strapline.first, let text = (firstStrapline["text"] as? String)?.trimmed.nilIfEmpty {
            header.author = text
        }
        let subtitleTexts = (subtitle + secondSubtitle).compactMap { $0["text"] as? String }.map(\.trimmed).filter { !$0.isEmpty && $0 != "•" }
        header.subtitle = subtitleTexts.joined(separator: " • ").nilIfEmpty
        if let last = subtitle.last, let text = (last["text"] as? String)?.trimmed,
           text.range(of: #"^(19|20)\d{2}$"#, options: .regularExpression) != nil {
            header.year = Int(text)
        }
        if header.artists.isEmpty {
            let withNav = subtitle.filter { browseEndpoint(of: $0)?["browseId"] != nil }
            if let run = withNav.first, let name = (run["text"] as? String)?.trimmed.nilIfEmpty {
                header.artists = [ArtistRef(name: name, browseId: browseEndpoint(of: run)?["browseId"] as? String)]
            }
        }
        let descriptionShelf = dict(dict(h["description"])?["musicDescriptionShelfRenderer"])
        header.descriptionText = textValue(descriptionShelf?["description"])?.trimmed.nilIfEmpty
        return header
    }

    static func parseImmersiveHeader(_ h: [String: Any]) -> ParsedHeader {
        var header = ParsedHeader()
        header.title = textValue(h["title"])?.trimmed.nilIfEmpty
        header.descriptionText = textValue(h["description"])?.trimmed.nilIfEmpty
        header.thumbnail = findThumbnailURL(in: h["thumbnail"]) ?? thumbnailURL(from: h)
        header.subtitle = textValue(h["monthlyListenerCount"])?.trimmed.nilIfEmpty
        return header
    }

    static func parseDetailHeader(_ h: [String: Any]) -> ParsedHeader {
        var header = ParsedHeader()
        header.title = textValue(h["title"])?.trimmed.nilIfEmpty
        header.thumbnail = findThumbnailURL(in: h["thumbnail"]) ?? findThumbnailURL(in: h["foregroundThumbnail"])
        let subtitle = runs(h["subtitle"])
        let secondSubtitle = runs(h["secondSubtitle"])
        let strapline = runs(h["straplineTextOne"])
        let texts = (subtitle + secondSubtitle).compactMap { $0["text"] as? String }.map(\.trimmed).filter { !$0.isEmpty && $0 != "•" }
        header.subtitle = texts.joined(separator: " • ").nilIfEmpty
        header.author = strapline.first.flatMap { ($0["text"] as? String)?.trimmed.nilIfEmpty }
            ?? subtitle.first.flatMap { ($0["text"] as? String)?.trimmed.nilIfEmpty }
        let evenRuns = (strapline.isEmpty ? subtitle : strapline).enumerated().compactMap { $0.offset % 2 == 0 ? $0.element : nil }
        let navRuns = evenRuns.filter { browseEndpoint(of: $0)?["browseId"] != nil }
        header.artists = navRuns.compactMap { run in
            guard let name = (run["text"] as? String)?.trimmed.nilIfEmpty else { return nil }
            return ArtistRef(name: name, browseId: browseEndpoint(of: run)?["browseId"] as? String)
        }
        if let last = subtitle.last, let text = (last["text"] as? String)?.trimmed,
           text.range(of: #"^(19|20)\d{2}$"#, options: .regularExpression) != nil {
            header.year = Int(text)
        }
        let descriptionShelf = dict(dict(h["description"])?["musicDescriptionShelfRenderer"])
        header.descriptionText = textValue(h["description"])?.trimmed.nilIfEmpty
            ?? textValue(descriptionShelf?["description"])?.trimmed.nilIfEmpty
        return header
    }

    static func parseSongs(from json: [String: Any]) -> [Song] {
        let renderers = collectDictionaries(in: json, key: "musicResponsiveListItemRenderer", limit: 500)
        var seen = Set<String>()
        var songs: [Song] = []
        for renderer in renderers {
            guard let song = song(fromRenderer: renderer), seen.insert(song.videoId).inserted else { continue }
            songs.append(song)
        }
        return songs
    }

    static func findContinuationToken(in json: [String: Any]) -> String? {
        let items = collectDictionaries(in: json, key: "continuationItemRenderer", limit: 20)
        for item in items {
            let command = dict(dict(item["continuationEndpoint"])?["continuationCommand"])
            if let token = command?["token"] as? String, !token.isEmpty {
                return token
            }
        }
        let commands = collectDictionaries(in: json, key: "continuationCommand", limit: 20)
        for command in commands {
            if let token = command["token"] as? String, !token.isEmpty {
                return token
            }
        }
        return nil
    }

    static func findPlaylistId(in json: [String: Any]) -> String? {
        if let micro = dict(dict(json["microformat"])?["microformatDataRenderer"]),
           let canonical = micro["urlCanonical"] as? String,
           let range = canonical.range(of: "list=") {
            let value = String(canonical[range.upperBound...]).components(separatedBy: "&").first ?? ""
            if !value.isEmpty { return normalizedPlaylistId(value) }
        }
        let endpoints = collectDictionaries(in: json, key: "watchPlaylistEndpoint", limit: 10)
        for endpoint in endpoints {
            if let playlistId = endpoint["playlistId"] as? String, !playlistId.isEmpty {
                return playlistId
            }
        }
        return nil
    }

    // MARK: Next (radio)

    static func parsePlaylistPanelSongs(from json: [String: Any]) -> [Song] {
        let renderers = collectDictionaries(in: json, key: "playlistPanelVideoRenderer", limit: 150)
        var seen = Set<String>()
        var songs: [Song] = []
        for r in renderers {
            let navigation = dict(r["navigationEndpoint"])
            guard let videoId = (r["videoId"] as? String)
                ?? (dict(navigation?["watchEndpoint"])?["videoId"] as? String),
                !videoId.isEmpty else { continue }
            let title = textValue(r["title"])?.trimmed ?? ""
            guard !title.isEmpty else { continue }
            var bylineRuns = runs(r["longBylineText"])
            if bylineRuns.isEmpty { bylineRuns = runs(r["shortBylineText"]) }
            let artistList = artists(from: bylineRuns)
            let album = albumRef(from: bylineRuns)
            var duration = textValue(r["lengthText"])?.trimmed
            if duration == nil || !isDurationText(duration ?? "") {
                duration = textValue(dict(r["thumbnailOverlayTimeStatusRenderer"])?["text"])?.trimmed
            }
            let song = Song(
                videoId: videoId,
                title: title,
                artists: artistList,
                album: album,
                durationText: (duration?.isEmpty == false) ? duration : nil,
                thumbnail: findThumbnailURL(in: r["thumbnail"]) ?? findThumbnailURL(in: r["thumbnailRenderer"]),
                isExplicit: isExplicit(r)
            )
            if seen.insert(videoId).inserted {
                songs.append(song)
            }
        }
        return songs
    }

    static func findAutomixEndpoint(in json: [String: Any]) -> [String: Any]? {
        let previews = collectDictionaries(in: json, key: "automixPreviewVideoRenderer", limit: 4)
        for preview in previews {
            let renderer = dict(dict(preview["content"])?["automixPlaylistVideoRenderer"])
            let endpoint = dict(dict(renderer?["navigationEndpoint"])?["watchPlaylistEndpoint"])
            if let endpoint, endpoint["playlistId"] as? String != nil {
                return endpoint
            }
        }
        return nil
    }
}
