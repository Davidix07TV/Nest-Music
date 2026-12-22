//
//  ListenTogetherClient.swift
//  Nest Music
//
//  Native Listen Together client. It speaks the same binary Protobuf protocol
//  as Android (metroproto/listentogether.proto) over WebSocket and keeps a
//  guest's player in sync with the room host.
//

import Combine
import Foundation

// MARK: - Domain types

enum LTConnectionState: String {
    case disconnected
    case connecting
    case connected
    case reconnecting
    case error

    var label: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting"
        case .connected: return "Connected"
        case .reconnecting: return "Reconnecting"
        case .error: return "Connection error"
        }
    }
}

enum LTRoomRole: String {
    case host
    case guest
    case none
}

struct LTTrackInfo: Hashable, Codable, Sendable {
    let id: String
    let title: String
    let artist: String
    let album: String?
    let duration: Int64
    let thumbnail: String?
    let suggestedBy: String?

    init(id: String, title: String, artist: String, album: String?, duration: Int64, thumbnail: String?, suggestedBy: String? = nil) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.thumbnail = thumbnail
        self.suggestedBy = suggestedBy
    }

    init(song: Song) {
        self.id = song.videoId
        self.title = song.title
        self.artist = song.subtitle
        self.album = song.album?.name
        self.duration = Int64(((song.durationSeconds ?? 0) * 1000).rounded())
        self.thumbnail = song.thumbnail
        self.suggestedBy = nil
    }

    var song: Song {
        let albumRef = album.flatMap { name -> AlbumRef? in
            let value = name.trimmed
            guard !value.isEmpty else { return nil }
            return AlbumRef(name: value, browseId: "")
        }
        return Song(
            videoId: id,
            title: title.isEmpty ? "Unknown" : title,
            artists: [ArtistRef(name: artist.isEmpty ? "Unknown artist" : artist, browseId: nil)],
            album: albumRef,
            durationText: duration > 0 ? formatDuration(Double(duration) / 1000.0) : nil,
            thumbnail: thumbnail,
            isExplicit: false
        )
    }
}

struct LTUserInfo: Identifiable, Hashable, Sendable {
    let userId: String
    var username: String
    var isHost: Bool
    var isConnected: Bool

    var id: String { userId }
}

struct LTRoomState: Hashable, Sendable {
    let roomCode: String
    var hostId: String
    var users: [LTUserInfo]
    var currentTrack: LTTrackInfo?
    var isPlaying: Bool
    var position: Int64
    var lastUpdate: Int64
    var volume: Double
    var queue: [LTTrackInfo]
    var revision: UInt64
}

struct LTJoinRequest: Identifiable, Hashable, Sendable {
    let userId: String
    let username: String
    var id: String { userId }
}

struct LTSuggestion: Identifiable, Hashable, Sendable {
    let suggestionId: String
    let fromUserId: String
    let fromUsername: String
    let trackInfo: LTTrackInfo
    var id: String { suggestionId }
}

private struct LTPlaybackAction {
    let action: String
    let trackId: String?
    let position: Int64?
    let trackInfo: LTTrackInfo?
    let insertNext: Bool?
    let queue: [LTTrackInfo]
    let queueTitle: String?
    let volume: Float?
    let serverTime: Int64?
    let revision: UInt64
    let capturedAtServerTime: Int64?
}

private struct LTSyncState {
    let currentTrack: LTTrackInfo?
    let isPlaying: Bool
    let position: Int64
    let lastUpdate: Int64
    let queue: [LTTrackInfo]?
    let volume: Float?
    let revision: UInt64
}

// MARK: - Protobuf wire codec

private enum LTProtoError: Error {
    case invalid
    case unsupportedCompression
}

private struct LTProtoWriter {
    private(set) var data = Data()

    mutating func writeVarint(_ value: UInt64) {
        var remaining = value
        while true {
            if remaining < 0x80 {
                data.append(UInt8(remaining))
                return
            }
            data.append(UInt8((remaining & 0x7F) | 0x80))
            remaining >>= 7
        }
    }

    mutating func writeTag(_ field: Int, wire: Int) {
        writeVarint(UInt64((field << 3) | wire))
    }

    mutating func writeString(_ field: Int, _ value: String) {
        let bytes = Array(value.utf8)
        guard !bytes.isEmpty else { return }
        writeTag(field, wire: 2)
        writeVarint(UInt64(bytes.count))
        data.append(contentsOf: bytes)
    }

    mutating func writeBytes(_ field: Int, _ bytes: Data) {
        guard !bytes.isEmpty else { return }
        writeTag(field, wire: 2)
        writeVarint(UInt64(bytes.count))
        data.append(bytes)
    }

    mutating func writeMessage(_ field: Int, _ nested: LTProtoWriter) {
        writeBytes(field, nested.data)
    }

    mutating func writeInt64(_ field: Int, _ value: Int64) {
        guard value != 0 else { return }
        writeTag(field, wire: 0)
        writeVarint(UInt64(bitPattern: value))
    }

    mutating func writeUInt64(_ field: Int, _ value: UInt64) {
        guard value != 0 else { return }
        writeTag(field, wire: 0)
        writeVarint(value)
    }

    mutating func writeBool(_ field: Int, _ value: Bool) {
        guard value else { return }
        writeTag(field, wire: 0)
        writeVarint(1)
    }

    mutating func writeFloat(_ field: Int, _ value: Float) {
        guard value != 0 else { return }
        writeTag(field, wire: 5)
        var bits = value.bitPattern.littleEndian
        withUnsafeBytes(of: &bits) { data.append(contentsOf: $0) }
    }
}

private struct LTProtoReader {
    private let bytes: [UInt8]
    private var index = 0

    init(_ data: Data) {
        bytes = [UInt8](data)
    }

    private var isAtEnd: Bool { index >= bytes.count }

    mutating func readTag() throws -> (field: Int, wire: Int)? {
        if isAtEnd { return nil }
        let tag = try readVarint()
        return (Int(tag >> 3), Int(tag & 0x07))
    }

    mutating func readVarint() throws -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            guard index < bytes.count, shift < 64 else { throw LTProtoError.invalid }
            let byte = bytes[index]
            index += 1
            result |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return result }
            shift += 7
        }
    }

    mutating func readFixed(_ count: Int) throws -> Data {
        guard count >= 0, index + count <= bytes.count else { throw LTProtoError.invalid }
        let slice = bytes[index..<(index + count)]
        index += count
        return Data(slice)
    }

    mutating func readLengthDelimited() throws -> Data {
        let length = try readVarint()
        guard length <= UInt64(bytes.count) else { throw LTProtoError.invalid }
        return try readFixed(Int(length))
    }
}

private struct LTProtoField {
    let number: Int
    let wire: Int
    let varint: UInt64?
    let bytes: Data?
}

private enum LTProto {
    static func fields(_ data: Data) throws -> [LTProtoField] {
        var reader = LTProtoReader(data)
        var result: [LTProtoField] = []
        while let tag = try reader.readTag() {
            switch tag.wire {
            case 0:
                let value = try reader.readVarint()
                result.append(LTProtoField(number: tag.field, wire: 0, varint: value, bytes: nil))
            case 1:
                let fixed = try reader.readFixed(8)
                result.append(LTProtoField(number: tag.field, wire: 1, varint: nil, bytes: fixed))
            case 2:
                let value = try reader.readLengthDelimited()
                result.append(LTProtoField(number: tag.field, wire: 2, varint: nil, bytes: value))
            case 5:
                let fixed = try reader.readFixed(4)
                result.append(LTProtoField(number: tag.field, wire: 5, varint: nil, bytes: fixed))
            default:
                throw LTProtoError.invalid
            }
        }
        return result
    }

    static func last(_ fields: [LTProtoField], _ number: Int) -> LTProtoField? {
        fields.last { $0.number == number }
    }

    static func string(_ fields: [LTProtoField], _ number: Int) -> String? {
        guard let field = last(fields, number), let bytes = field.bytes else { return nil }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func int64(_ fields: [LTProtoField], _ number: Int) -> Int64? {
        guard let value = last(fields, number)?.varint else { return nil }
        return Int64(bitPattern: value)
    }

    static func uint64(_ fields: [LTProtoField], _ number: Int) -> UInt64? {
        last(fields, number)?.varint
    }

    static func bool(_ fields: [LTProtoField], _ number: Int) -> Bool? {
        last(fields, number)?.varint.map { $0 != 0 }
    }

    static func float(_ fields: [LTProtoField], _ number: Int) -> Float? {
        guard let data = last(fields, number)?.bytes, data.count == 4 else { return nil }
        let bytes = [UInt8](data)
        let bits = UInt32(bytes[0])
            | (UInt32(bytes[1]) << 8)
            | (UInt32(bytes[2]) << 16)
            | (UInt32(bytes[3]) << 24)
        return Float(bitPattern: bits)
    }

    static func messages(_ fields: [LTProtoField], _ number: Int) -> [Data] {
        fields.filter { $0.number == number && $0.wire == 2 }.compactMap(\.bytes)
    }

    // MARK: Envelope

    static func envelope(type: String, payload: Data) -> Data {
        var writer = LTProtoWriter()
        writer.writeString(1, type)
        writer.writeBytes(2, payload)
        return writer.data
    }

    static func decodeEnvelope(_ data: Data) throws -> (type: String, payload: Data) {
        let f = try fields(data)
        guard string(f, 1) != nil else { throw LTProtoError.invalid }
        if bool(f, 3) == true {
            throw LTProtoError.unsupportedCompression
        }
        return (string(f, 1) ?? "", last(f, 2)?.bytes ?? Data())
    }

    // MARK: Encoding payloads

    static func encodeTrack(_ track: LTTrackInfo) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, track.id)
        w.writeString(2, track.title)
        w.writeString(3, track.artist)
        w.writeString(4, track.album ?? "")
        w.writeInt64(5, track.duration)
        w.writeString(6, track.thumbnail ?? "")
        w.writeString(7, track.suggestedBy ?? "")
        return w.data
    }

    static func encodeCreateRoom(username: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, username)
        return w.data
    }

    static func encodeJoinRoom(roomCode: String, username: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, roomCode.uppercased())
        w.writeString(2, username)
        return w.data
    }

    static func encodeApproveJoin(userId: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, userId)
        return w.data
    }

    static func encodeRejectJoin(userId: String, reason: String?) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, userId)
        w.writeString(2, reason ?? "")
        return w.data
    }

    static func encodeKickUser(userId: String, reason: String?) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, userId)
        w.writeString(2, reason ?? "")
        return w.data
    }

    static func encodeTransferHost(newHostId: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, newHostId)
        return w.data
    }

    static func encodePing(clientTime: Int64, sequence: UInt64) -> Data {
        var w = LTProtoWriter()
        w.writeInt64(1, clientTime)
        w.writeUInt64(2, sequence)
        return w.data
    }

    static func encodeBufferReady(trackId: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, trackId)
        return w.data
    }

    static func encodeReconnect(sessionToken: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, sessionToken)
        return w.data
    }

    static func encodePlaybackAction(
        action: String,
        trackId: String? = nil,
        position: Int64? = nil,
        trackInfo: LTTrackInfo? = nil,
        insertNext: Bool? = nil,
        queue: [LTTrackInfo]? = nil,
        queueTitle: String? = nil,
        volume: Float? = nil,
        serverTime: Int64? = nil,
        revision: UInt64 = 0
    ) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, action)
        if let trackId { w.writeString(2, trackId) }
        if let position { w.writeInt64(3, position) }
        if let trackInfo { w.writeMessage(4, encodeTrackMessage(trackInfo)) }
        if let insertNext, insertNext { w.writeBool(5, true) }
        if let queue {
            for track in queue {
                w.writeMessage(6, encodeTrackMessage(track))
            }
        }
        if let queueTitle { w.writeString(7, queueTitle) }
        if let volume { w.writeFloat(8, volume) }
        if let serverTime { w.writeInt64(9, serverTime) }
        w.writeUInt64(10, revision)
        return w.data
    }

    private static func encodeTrackMessage(_ track: LTTrackInfo) -> LTProtoWriter {
        var w = LTProtoWriter()
        w.writeString(1, track.id)
        w.writeString(2, track.title)
        w.writeString(3, track.artist)
        w.writeString(4, track.album ?? "")
        w.writeInt64(5, track.duration)
        w.writeString(6, track.thumbnail ?? "")
        w.writeString(7, track.suggestedBy ?? "")
        return w
    }

    static func encodeSuggestTrack(_ track: LTTrackInfo) -> Data {
        var w = LTProtoWriter()
        w.writeMessage(1, encodeTrackMessage(track))
        return w.data
    }

    static func encodeSuggestionId(_ id: String) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, id)
        return w.data
    }

    static func encodeSuggestionReject(id: String, reason: String?) -> Data {
        var w = LTProtoWriter()
        w.writeString(1, id)
        w.writeString(2, reason ?? "")
        return w.data
    }

    // MARK: Decoding payloads

    static func decodeTrack(_ data: Data) throws -> LTTrackInfo {
        let f = try fields(data)
        return LTTrackInfo(
            id: string(f, 1) ?? "",
            title: string(f, 2) ?? "",
            artist: string(f, 3) ?? "",
            album: (string(f, 4) ?? "").nilIfEmpty,
            duration: int64(f, 5) ?? 0,
            thumbnail: (string(f, 6) ?? "").nilIfEmpty,
            suggestedBy: (string(f, 7) ?? "").nilIfEmpty
        )
    }

    static func decodeUser(_ data: Data) throws -> LTUserInfo {
        let f = try fields(data)
        return LTUserInfo(
            userId: string(f, 1) ?? "",
            username: string(f, 2) ?? "",
            isHost: bool(f, 3) ?? false,
            isConnected: bool(f, 4) ?? true
        )
    }

    static func decodeRoomState(_ data: Data) throws -> LTRoomState {
        let f = try fields(data)
        let users = try messages(f, 3).map(decodeUser)
        let queue = try messages(f, 9).map(decodeTrack)
        return LTRoomState(
            roomCode: string(f, 1) ?? "",
            hostId: string(f, 2) ?? "",
            users: users,
            currentTrack: try last(f, 4)?.bytes.map(decodeTrack),
            isPlaying: bool(f, 5) ?? false,
            position: int64(f, 6) ?? 0,
            lastUpdate: int64(f, 7) ?? 0,
            volume: Double(float(f, 8) ?? 1.0),
            queue: queue,
            revision: uint64(f, 10) ?? 0
        )
    }

    static func decodePlaybackAction(_ data: Data) throws -> LTPlaybackAction {
        let f = try fields(data)
        let action = string(f, 1) ?? ""
        var position = int64(f, 3)
        if position == nil && (action == "play" || action == "pause" || action == "seek") {
            position = 0
        }
        return LTPlaybackAction(
            action: action,
            trackId: (string(f, 2) ?? "").nilIfEmpty,
            position: position,
            trackInfo: try last(f, 4)?.bytes.map(decodeTrack),
            insertNext: (bool(f, 5) ?? false) ? true : nil,
            queue: try messages(f, 6).map(decodeTrack),
            queueTitle: (string(f, 7) ?? "").nilIfEmpty,
            volume: float(f, 8),
            serverTime: int64(f, 9),
            revision: uint64(f, 10) ?? 0,
            capturedAtServerTime: int64(f, 11)
        )
    }

    static func decodeSyncState(_ data: Data) throws -> LTSyncState {
        let f = try fields(data)
        return LTSyncState(
            currentTrack: try last(f, 1)?.bytes.map(decodeTrack),
            isPlaying: bool(f, 2) ?? false,
            position: int64(f, 3) ?? 0,
            lastUpdate: int64(f, 4) ?? 0,
            queue: try messages(f, 5).map(decodeTrack),
            volume: float(f, 6),
            revision: uint64(f, 7) ?? 0
        )
    }

    static func decodePong(_ data: Data) throws -> (clientTime: Int64, serverReceive: Int64, serverSend: Int64) {
        let f = try fields(data)
        return (int64(f, 1) ?? 0, int64(f, 2) ?? 0, int64(f, 3) ?? 0)
    }
}

// MARK: - Server clock

private struct LTServerClock {
    private var offsetMs: Double?
    private var bestRoundTripMs: Double = .greatestFiniteMagnitude

    mutating func reset() {
        offsetMs = nil
        bestRoundTripMs = .greatestFiniteMagnitude
    }

    mutating func recordPong(clientTime: Int64, serverReceive: Int64, serverSend: Int64) {
        let received = LTNow.milliseconds()
        guard clientTime > 0, clientTime <= received, received - clientTime <= 60_000 else { return }
        guard serverReceive > 0, serverSend >= serverReceive else { return }
        let roundTrip = Double(received - clientTime)
        let processing = Double(serverSend - serverReceive)
        let networkRoundTrip = max(0, roundTrip - processing)
        let sampleOffset = Double(serverSend) + networkRoundTrip / 2.0 - Double(received)
        let isGoodSample = networkRoundTrip <= bestRoundTripMs + 50
        bestRoundTripMs = min(bestRoundTripMs, networkRoundTrip)
        let weight = offsetMs == nil ? 1.0 : (isGoodSample ? 0.25 : 0.05)
        if let offsetMs {
            self.offsetMs = offsetMs + weight * (sampleOffset - offsetMs)
        } else {
            offsetMs = sampleOffset
        }
    }

    func nowMs() -> Int64 {
        let base = LTNow.milliseconds()
        guard let offsetMs else { return base }
        return base + Int64(offsetMs.rounded())
    }
}

private enum LTNow {
    static func milliseconds() -> Int64 {
        Int64((Date().timeIntervalSince1970 * 1000.0).rounded())
    }
}

// MARK: - WebSocket delegate

private final class LTWebSocketDelegate: NSObject, URLSessionWebSocketDelegate {
    var onOpen: ((URLSessionWebSocketTask) -> Void)?
    var onClose: ((URLSessionWebSocketTask, Error?) -> Void)?

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocolName: String?) {
        onOpen?(webSocketTask)
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        onClose?(webSocketTask, nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let webSocketTask = task as? URLSessionWebSocketTask else { return }
        onClose?(webSocketTask, error)
    }
}

// MARK: - Client

final class ListenTogetherClient: ObservableObject {
    static let shared = ListenTogetherClient()

    @Published private(set) var connectionState: LTConnectionState = .disconnected
    @Published private(set) var room: LTRoomState?
    @Published private(set) var role: LTRoomRole = .none
    @Published private(set) var userId: String?
    @Published private(set) var pendingJoinRequests: [LTJoinRequest] = []
    @Published private(set) var pendingSuggestions: [LTSuggestion] = []
    @Published private(set) var statusMessage: String?
    @Published var errorMessage: String?

    var isInRoom: Bool { room != nil }
    var isHost: Bool { role == .host && room != nil }
    var isGuest: Bool { role == .guest && room != nil }

    private enum PendingAction {
        case create(username: String)
        case join(roomCode: String, username: String)
    }

    private enum SessionKeys {
        static let token = "nest.lt.sessionToken"
        static let roomCode = "nest.lt.roomCode"
        static let userId = "nest.lt.userId"
        static let isHost = "nest.lt.isHost"
        static let timestamp = "nest.lt.timestamp"
    }

    private let defaults = UserDefaults.standard
    private let socketDelegate = LTWebSocketDelegate()
    private lazy var socketSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 86_400
        return URLSession(configuration: configuration, delegate: socketDelegate, delegateQueue: .main)
    }()

    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var syncTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?

    private var pendingAction: PendingAction?
    private var sessionToken: String?
    private var storedUsername: String?
    private var storedRoomCode: String?
    private var wasHost = false
    private var sessionTimestamp: Int64 = 0
    private var reconnectAttempt = 0
    private let maxReconnectAttempts = 6
    private var isIntentionalDisconnect = false
    private var serverClock = LTServerClock()
    private var pingSequence: UInt64 = 0

    // Host sync memory
    private var lastSentTrackId: String?
    private var lastSentIsPlaying = false
    private var lastSentPositionMs: Int64 = 0
    private var lastSentAtServerMs: Int64 = 0
    private var lastSentQueueIds: [String] = []
    private var lastSentVolume: Double = 1.0
    private var lastRevision: UInt64 = 0

    // Guest buffer memory
    private var pendingBufferTrackId: String?
    private var guestPendingPlayAfterLoad = false
    private var guestPendingSeekMs: Int64?
    private var guestNeedsQueueSync = false

    var hasPersistedSession: Bool {
        guard let sessionToken, !sessionToken.isEmpty, let storedRoomCode, !storedRoomCode.isEmpty else { return false }
        return LTNow.milliseconds() - sessionTimestamp < 10 * 60 * 1000
    }

    private init() {
        socketDelegate.onOpen = { [weak self] task in
            self?.handleOpen(task)
        }
        socketDelegate.onClose = { [weak self] task, error in
            self?.handleClose(task, error: error)
        }
        loadPersistedSession()
    }

    // MARK: - Session persistence

    private func loadPersistedSession() {
        let token = defaults.string(forKey: SessionKeys.token) ?? ""
        let code = defaults.string(forKey: SessionKeys.roomCode) ?? ""
        let timestamp = Int64(defaults.double(forKey: SessionKeys.timestamp))
        guard !token.isEmpty, !code.isEmpty, LTNow.milliseconds() - timestamp < 10 * 60 * 1000 else {
            clearPersistedSession()
            return
        }
        sessionToken = token
        storedRoomCode = code
        let savedUser = defaults.string(forKey: SessionKeys.userId) ?? ""
        if !savedUser.isEmpty { userId = savedUser }
        wasHost = defaults.bool(forKey: SessionKeys.isHost)
        sessionTimestamp = timestamp
    }

    private func persistSession() {
        guard let sessionToken, let storedRoomCode else { return }
        sessionTimestamp = LTNow.milliseconds()
        defaults.set(sessionToken, forKey: SessionKeys.token)
        defaults.set(storedRoomCode, forKey: SessionKeys.roomCode)
        defaults.set(userId ?? "", forKey: SessionKeys.userId)
        defaults.set(wasHost, forKey: SessionKeys.isHost)
        defaults.set(Double(sessionTimestamp), forKey: SessionKeys.timestamp)
    }

    private func clearPersistedSession() {
        defaults.removeObject(forKey: SessionKeys.token)
        defaults.removeObject(forKey: SessionKeys.roomCode)
        defaults.removeObject(forKey: SessionKeys.userId)
        defaults.removeObject(forKey: SessionKeys.isHost)
        defaults.removeObject(forKey: SessionKeys.timestamp)
    }

    /// Called when the Listen Together tab appears: silently resumes a recent session.
    func resumeSessionIfAvailable() {
        guard room == nil, connectionState == .disconnected, hasPersistedSession else { return }
        connect()
    }

    // MARK: - Connection lifecycle

    private func serverURL() -> String? {
        let configured = AppSettings.shared.listenTogetherServerUrl.trimmed
        let value = configured.isEmpty ? AppSettings.defaultListenTogetherServer : configured
        return value.isEmpty ? nil : value
    }

    func connect() {
        guard connectionState != .connected && connectionState != .connecting else { return }
        guard let serverURL = serverURL(), let url = URL(string: serverURL),
              let scheme = url.scheme?.lowercased(), scheme == "ws" || scheme == "wss" else {
            errorMessage = "No valid Listen Together server configured."
            connectionState = .error
            return
        }
        reconnectTask?.cancel()
        reconnectTask = nil
        errorMessage = nil
        statusMessage = "Connecting…"
        connectionState = .connecting
        isIntentionalDisconnect = false
        serverClock.reset()

        var request = URLRequest(url: url)
        request.setValue("com.nestmusic.music", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        let task = socketSession.webSocketTask(with: request)
        webSocketTask = task
        task.resume()
    }

    private func handleOpen(_ task: URLSessionWebSocketTask) {
        guard task === webSocketTask else { return }
        connectionState = .connected
        reconnectAttempt = 0
        errorMessage = nil
        startReceiveLoop(task)
        startPingLoop()

        if let sessionToken, storedRoomCode != nil {
            statusMessage = "Rejoining room…"
            sendEnvelope("reconnect", payload: LTProto.encodeReconnect(sessionToken: sessionToken))
        } else if let action = pendingAction {
            pendingAction = nil
            execute(action)
        } else {
            statusMessage = nil
        }
    }

    private func execute(_ action: PendingAction) {
        switch action {
        case .create(let username):
            statusMessage = "Creating room…"
            sendEnvelope("create_room", payload: LTProto.encodeCreateRoom(username: username))
        case .join(let roomCode, let username):
            statusMessage = "Joining room…"
            sendEnvelope("join_room", payload: LTProto.encodeJoinRoom(roomCode: roomCode, username: username))
        }
    }

    private func handleClose(_ task: URLSessionWebSocketTask, error: Error?) {
        guard task === webSocketTask else { return }
        webSocketTask = nil
        pingTask?.cancel()
        receiveTask?.cancel()
        pingTask = nil
        receiveTask = nil
        syncTask?.cancel()
        syncTask = nil

        if isIntentionalDisconnect {
            isIntentionalDisconnect = false
            connectionState = .disconnected
            statusMessage = nil
            return
        }
        if sessionToken != nil || room != nil || pendingAction != nil {
            scheduleReconnect(reason: error?.localizedDescription)
        } else {
            connectionState = .error
            statusMessage = nil
            if errorMessage == nil, let error {
                errorMessage = "Connection failed: \(error.localizedDescription)"
            } else if errorMessage == nil {
                errorMessage = "Connection to the Listen Together server failed."
            }
        }
    }

    private func scheduleReconnect(reason: String?) {
        reconnectTask?.cancel()
        guard reconnectAttempt < maxReconnectAttempts else {
            connectionState = .error
            statusMessage = nil
            errorMessage = "Connection lost\(reason.map { ": \($0)" } ?? ""). Tap Reconnect to try again."
            if room == nil {
                pendingAction = nil
                sessionToken = nil
                storedRoomCode = nil
                clearPersistedSession()
            }
            return
        }
        reconnectAttempt += 1
        connectionState = .reconnecting
        statusMessage = "Reconnecting… (\(reconnectAttempt)/\(maxReconnectAttempts))"
        let delay = min(30.0, pow(2.0, Double(reconnectAttempt - 1))) + Double.random(in: 0...0.4)
        reconnectTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return
            }
            await MainActor.run {
                guard let self, self.connectionState == .reconnecting else { return }
                self.connectionState = .disconnected
                self.connect()
            }
        }
    }

    private func forceReconnect() {
        reconnectTask?.cancel()
        reconnectTask = nil
        if let task = webSocketTask {
            webSocketTask = nil
            task.cancel(with: .goingAway, reason: nil)
        }
        pingTask?.cancel()
        receiveTask?.cancel()
        syncTask?.cancel()
        reconnectAttempt = 0
        connectionState = .disconnected
        connect()
    }

    private func startReceiveLoop(_ task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    let data: Data
                    switch message {
                    case .data(let value):
                        data = value
                    case .string(let value):
                        data = Data(value.utf8)
                    @unknown default:
                        continue
                    }
                    await MainActor.run {
                        guard let self, task === self.webSocketTask else { return }
                        self.handleEnvelope(data)
                    }
                } catch {
                    if Task.isCancelled { return }
                    await MainActor.run {
                        self?.handleClose(task, error: error)
                    }
                    return
                }
            }
        }
    }

    private func startPingLoop() {
        pingTask?.cancel()
        pingTask = Task { [weak self] in
            for _ in 0..<3 {
                guard !Task.isCancelled else { return }
                await MainActor.run { self?.sendPing() }
                do {
                    try await Task.sleep(nanoseconds: 250_000_000)
                } catch {
                    return
                }
            }
            while !Task.isCancelled {
                await MainActor.run { self?.sendPing() }
                do {
                    try await Task.sleep(nanoseconds: 15_000_000_000)
                } catch {
                    return
                }
            }
        }
    }

    private func sendPing() {
        pingSequence += 1
        sendEnvelope("ping", payload: LTProto.encodePing(clientTime: LTNow.milliseconds(), sequence: pingSequence))
    }

    private func sendEnvelope(_ type: String, payload: Data) {
        guard let task = webSocketTask else { return }
        let envelope = LTProto.envelope(type: type, payload: payload)
        task.send(.data(envelope), completionHandler: { [weak self] error in
            guard let error else { return }
            DispatchQueue.main.async {
                self?.handleClose(task, error: error)
            }
        })
    }

    // MARK: - Public actions

    func createRoom(username: String) {
        let name = username.trimmed
        guard !name.isEmpty else {
            errorMessage = "Enter a username first."
            return
        }
        storedUsername = name
        wasHost = false
        sessionToken = nil
        storedRoomCode = nil
        room = nil
        role = .none
        pendingJoinRequests = []
        pendingSuggestions = []
        errorMessage = nil
        clearPersistedSession()
        let action = PendingAction.create(username: name)
        if connectionState == .connected {
            execute(action)
        } else {
            pendingAction = action
            reconnectTask?.cancel()
            if connectionState == .connecting {
                return
            }
            if let task = webSocketTask {
                webSocketTask = nil
                task.cancel(with: .goingAway, reason: nil)
            }
            pingTask?.cancel()
            receiveTask?.cancel()
            syncTask?.cancel()
            connectionState = .disconnected
            connect()
        }
    }

    func joinRoom(roomCode: String, username: String) {
        let name = username.trimmed
        let code = roomCode.uppercased().filter { $0.isLetter || $0.isNumber }
        guard !name.isEmpty else {
            errorMessage = "Enter a username first."
            return
        }
        guard code.count == 8 else {
            errorMessage = "A room code has 8 characters."
            return
        }
        storedUsername = name
        wasHost = false
        sessionToken = nil
        storedRoomCode = nil
        room = nil
        role = .none
        pendingJoinRequests = []
        pendingSuggestions = []
        errorMessage = nil
        clearPersistedSession()
        let action = PendingAction.join(roomCode: code, username: name)
        if connectionState == .connected {
            execute(action)
        } else {
            pendingAction = action
            reconnectTask?.cancel()
            if connectionState == .connecting {
                return
            }
            if let task = webSocketTask {
                webSocketTask = nil
                task.cancel(with: .goingAway, reason: nil)
            }
            pingTask?.cancel()
            receiveTask?.cancel()
            syncTask?.cancel()
            connectionState = .disconnected
            connect()
        }
    }

    func leaveRoom() {
        if webSocketTask != nil {
            sendEnvelope("leave_room", payload: Data())
        }
        finishLeaving()
    }

    func disconnect() {
        finishLeaving()
    }

    /// Retry after all automatic reconnect attempts failed, keeping the room session.
    func reconnect() {
        guard connectionState == .error || connectionState == .disconnected else { return }
        errorMessage = nil
        reconnectAttempt = 0
        forceReconnect()
    }

    private func finishLeaving() {
        isIntentionalDisconnect = true
        reconnectTask?.cancel()
        pingTask?.cancel()
        receiveTask?.cancel()
        syncTask?.cancel()
        reconnectTask = nil
        pingTask = nil
        receiveTask = nil
        syncTask = nil
        pendingAction = nil
        sessionToken = nil
        storedRoomCode = nil
        wasHost = false
        serverClock.reset()

        let task = webSocketTask
        webSocketTask = nil
        task?.cancel(with: .normalClosure, reason: nil)

        room = nil
        role = .none
        userId = nil
        pendingJoinRequests = []
        pendingSuggestions = []
        pendingBufferTrackId = nil
        guestPendingPlayAfterLoad = false
        guestPendingSeekMs = nil
        lastSentTrackId = nil
        lastSentQueueIds = []
        statusMessage = nil
        connectionState = .disconnected
        clearPersistedSession()
        updateEngineLock(false)
        Task { @MainActor in
            PlaybackEngine.shared.setLocked(false)
        }
    }

    func approveJoin(_ request: LTJoinRequest) {
        pendingJoinRequests.removeAll { $0.userId == request.userId }
        sendEnvelope("approve_join", payload: LTProto.encodeApproveJoin(userId: request.userId))
    }

    func rejectJoin(_ request: LTJoinRequest, reason: String = "Rejected by host") {
        pendingJoinRequests.removeAll { $0.userId == request.userId }
        sendEnvelope("reject_join", payload: LTProto.encodeRejectJoin(userId: request.userId, reason: reason))
    }

    func kickUser(_ user: LTUserInfo, reason: String = "Removed by host") {
        guard user.userId != userId else { return }
        sendEnvelope("kick_user", payload: LTProto.encodeKickUser(userId: user.userId, reason: reason))
    }

    func transferHost(to user: LTUserInfo) {
        guard user.userId != userId else { return }
        sendEnvelope("transfer_host", payload: LTProto.encodeTransferHost(newHostId: user.userId))
    }

    func approveSuggestion(_ suggestion: LTSuggestion) {
        pendingSuggestions.removeAll { $0.suggestionId == suggestion.suggestionId }
        sendEnvelope("approve_suggestion", payload: LTProto.encodeSuggestionId(suggestion.suggestionId))
    }

    func rejectSuggestion(_ suggestion: LTSuggestion, reason: String = "Rejected by host") {
        pendingSuggestions.removeAll { $0.suggestionId == suggestion.suggestionId }
        sendEnvelope("reject_suggestion", payload: LTProto.encodeSuggestionReject(id: suggestion.suggestionId, reason: reason))
    }

    func suggestTrack(_ song: Song) {
        sendEnvelope("suggest_track", payload: LTProto.encodeSuggestTrack(LTTrackInfo(song: song)))
    }

    func requestSync() {
        sendEnvelope("request_sync", payload: Data())
    }

    private func updateEngineLock(_ locked: Bool) {
        Task { @MainActor in
            PlaybackEngine.shared.setLocked(locked)
        }
    }

    // MARK: - Incoming messages

    private func handleEnvelope(_ data: Data) {
        do {
            let envelope = try LTProto.decodeEnvelope(data)
            let payload = envelope.payload
            switch envelope.type {
            case "room_created":
                let f = try LTProto.fields(payload)
                let code = LTProto.string(f, 1) ?? ""
                let hostId = LTProto.string(f, 2) ?? ""
                let token = LTProto.string(f, 3) ?? ""
                userId = hostId
                role = .host
                wasHost = true
                sessionToken = token
                storedRoomCode = code
                lastRevision = 0
                lastSentTrackId = nil
                lastSentQueueIds = []
                room = LTRoomState(
                    roomCode: code,
                    hostId: hostId,
                    users: [LTUserInfo(userId: hostId, username: storedUsername ?? "Host", isHost: true, isConnected: true)],
                    currentTrack: nil,
                    isPlaying: false,
                    position: 0,
                    lastUpdate: LTNow.milliseconds(),
                    volume: 1,
                    queue: [],
                    revision: 0
                )
                pendingJoinRequests = []
                pendingSuggestions = []
                errorMessage = nil
                statusMessage = "Room created — share the code"
                persistSession()
                Task { @MainActor in
                    PlaybackEngine.shared.setLocked(false)
                }
                startSyncLoop()

            case "join_request":
                let f = try LTProto.fields(payload)
                let request = LTJoinRequest(userId: LTProto.string(f, 1) ?? "", username: LTProto.string(f, 2) ?? "")
                guard !request.userId.isEmpty else { return }
                if AppSettings.shared.blockedListenTogetherUsers.contains(where: { $0.caseInsensitiveCompare(request.username) == .orderedSame }) {
                    sendEnvelope("reject_join", payload: LTProto.encodeRejectJoin(userId: request.userId, reason: "You are blocked"))
                    return
                }
                if !pendingJoinRequests.contains(where: { $0.userId == request.userId }) {
                    pendingJoinRequests.append(request)
                }
                if role == .host && AppSettings.shared.listenTogetherAutoApprove {
                    approveJoin(request)
                }

            case "join_approved":
                let f = try LTProto.fields(payload)
                let code = LTProto.string(f, 1) ?? ""
                let newUserId = LTProto.string(f, 2) ?? ""
                let token = LTProto.string(f, 3) ?? ""
                let stateData = LTProto.last(f, 4)?.bytes ?? Data()
                let state = try LTProto.decodeRoomState(stateData)
                userId = newUserId
                role = .guest
                wasHost = false
                sessionToken = token
                storedRoomCode = code
                pendingJoinRequests = []
                pendingSuggestions = []
                errorMessage = nil
                statusMessage = "Joined room \(code)"
                applyRoomState(state, loadPlayback: true)
                persistSession()
                Task { @MainActor in
                    PlaybackEngine.shared.setLocked(true)
                }
                startSyncLoop()

            case "join_rejected":
                let f = try LTProto.fields(payload)
                let reason = LTProto.string(f, 1) ?? "Join request denied"
                errorMessage = "Join rejected: \(reason)"
                statusMessage = nil

            case "user_joined":
                let f = try LTProto.fields(payload)
                let joinedId = LTProto.string(f, 1) ?? ""
                let username = LTProto.string(f, 2) ?? ""
                guard !joinedId.isEmpty, var current = room else { return }
                if let index = current.users.firstIndex(where: { $0.userId == joinedId }) {
                    current.users[index].username = username
                    current.users[index].isConnected = true
                    current.users[index].isHost = joinedId == current.hostId
                } else {
                    current.users.append(LTUserInfo(userId: joinedId, username: username, isHost: joinedId == current.hostId, isConnected: true))
                }
                pendingJoinRequests.removeAll { $0.userId == joinedId }
                room = current

            case "user_left":
                let f = try LTProto.fields(payload)
                let leftId = LTProto.string(f, 1) ?? ""
                guard var current = room else { return }
                current.users.removeAll { $0.userId == leftId }
                room = current

            case "user_reconnected":
                let f = try LTProto.fields(payload)
                let targetId = LTProto.string(f, 1) ?? ""
                let username = LTProto.string(f, 2) ?? ""
                guard !targetId.isEmpty, var current = room else { return }
                if let index = current.users.firstIndex(where: { $0.userId == targetId }) {
                    current.users[index].isConnected = true
                    if !username.isEmpty { current.users[index].username = username }
                } else {
                    current.users.append(LTUserInfo(userId: targetId, username: username, isHost: targetId == current.hostId, isConnected: true))
                }
                room = current

            case "user_disconnected":
                let f = try LTProto.fields(payload)
                let targetId = LTProto.string(f, 1) ?? ""
                guard var current = room, let index = current.users.firstIndex(where: { $0.userId == targetId }) else { return }
                current.users[index].isConnected = false
                room = current

            case "host_changed":
                let f = try LTProto.fields(payload)
                let newHostId = LTProto.string(f, 1) ?? ""
                let newHostName = LTProto.string(f, 2) ?? ""
                guard var current = room else { return }
                current.hostId = newHostId
                for index in current.users.indices {
                    current.users[index].isHost = current.users[index].userId == newHostId
                    if current.users[index].userId == newHostId && !newHostName.isEmpty {
                        current.users[index].username = newHostName
                    }
                }
                room = current
                if newHostId == userId {
                    role = .host
                    wasHost = true
                    lastSentTrackId = nil
                    lastSentQueueIds = []
                    updateEngineLock(false)
                    startSyncLoop()
                    persistSession()
                } else {
                    role = .guest
                    wasHost = false
                    lastSentTrackId = nil
                    lastSentQueueIds = []
                    updateEngineLock(true)
                    persistSession()
                }

            case "kicked":
                let f = try LTProto.fields(payload)
                let reason = LTProto.string(f, 1) ?? "Removed by host"
                errorMessage = "Removed from the room: \(reason)"
                finishLeaving()
                errorMessage = "Removed from the room: \(reason)"

            case "sync_playback":
                let action = try LTProto.decodePlaybackAction(payload)
                handlePlaybackAction(action)

            case "sync_state":
                let state = try LTProto.decodeSyncState(payload)
                guard role == .guest || role == .none else { return }
                let snapshot = LTRoomState(
                    roomCode: room?.roomCode ?? storedRoomCode ?? "",
                    hostId: room?.hostId ?? "",
                    users: room?.users ?? [],
                    currentTrack: state.currentTrack,
                    isPlaying: state.isPlaying,
                    position: state.position,
                    lastUpdate: state.lastUpdate,
                    volume: Double(state.volume ?? 1.0),
                    queue: state.queue ?? room?.queue ?? [],
                    revision: state.revision
                )
                applyRoomState(snapshot, loadPlayback: true)

            case "buffer_wait":
                if role == .host {
                    let f = try LTProto.fields(payload)
                    let waiting = LTProto.messages(f, 2).map { String(decoding: $0, as: UTF8.self) }
                    statusMessage = waiting.isEmpty ? "Waiting for listeners…" : "Waiting for \(waiting.count) listener\(waiting.count == 1 ? "" : "s")…"
                }

            case "buffer_complete":
                if role == .host {
                    statusMessage = nil
                }

            case "pong":
                let pong = try LTProto.decodePong(payload)
                serverClock.recordPong(clientTime: pong.clientTime, serverReceive: pong.serverReceive, serverSend: pong.serverSend)

            case "reconnected":
                let f = try LTProto.fields(payload)
                let code = LTProto.string(f, 1) ?? ""
                let newUserId = LTProto.string(f, 2) ?? ""
                let stateData = LTProto.last(f, 3)?.bytes ?? Data()
                let state = try LTProto.decodeRoomState(stateData)
                let isHostNow = LTProto.bool(f, 4) ?? false
                userId = newUserId
                storedRoomCode = code
                wasHost = isHostNow
                role = isHostNow ? .host : .guest
                lastSentTrackId = nil
                lastSentQueueIds = []
                applyRoomState(state, loadPlayback: !isHostNow)
                persistSession()
                Task { @MainActor in
                    PlaybackEngine.shared.setLocked(!isHostNow)
                }
                startSyncLoop()
                if isHostNow {
                    // Force the host snapshot to be re-sent on the next tick.
                    lastSentTrackId = nil
                } else {
                    requestSync()
                }

            case "suggestion_received":
                let f = try LTProto.fields(payload)
                let suggestionId = LTProto.string(f, 1) ?? ""
                guard !suggestionId.isEmpty else { return }
                let suggestion = LTSuggestion(
                    suggestionId: suggestionId,
                    fromUserId: LTProto.string(f, 2) ?? "",
                    fromUsername: LTProto.string(f, 3) ?? "",
                    trackInfo: try LTProto.last(f, 4)?.bytes.map(LTProto.decodeTrack) ?? LTTrackInfo(id: "", title: "", artist: "", album: nil, duration: 0, thumbnail: nil)
                )
                if role == .host && AppSettings.shared.listenTogetherAutoApproveSuggestions {
                    approveSuggestion(suggestion)
                } else if !pendingSuggestions.contains(where: { $0.suggestionId == suggestionId }) {
                    pendingSuggestions.append(suggestion)
                }

            case "suggestion_approved":
                let f = try LTProto.fields(payload)
                let suggestionId = LTProto.string(f, 1) ?? ""
                pendingSuggestions.removeAll { $0.suggestionId == suggestionId }
                if let track = try LTProto.last(f, 2)?.bytes.map(LTProto.decodeTrack) {
                    if role == .host {
                        Task { @MainActor in
                            PlaybackEngine.shared.remoteAppendUpcoming(track.song)
                        }
                    }
                    if var current = room {
                        if !current.queue.contains(where: { $0.id == track.id }) {
                            current.queue.append(track)
                            room = current
                        }
                    }
                }

            case "suggestion_rejected":
                let f = try LTProto.fields(payload)
                let suggestionId = LTProto.string(f, 1) ?? ""
                pendingSuggestions.removeAll { $0.suggestionId == suggestionId }

            case "error":
                let f = try LTProto.fields(payload)
                let code = LTProto.string(f, 1) ?? ""
                let message = LTProto.string(f, 2) ?? "Unknown server error"
                errorMessage = message.isEmpty ? code : message
                statusMessage = nil
                if room == nil {
                    pendingAction = nil
                    if sessionToken == nil {
                        connectionState = .error
                    }
                }

            default:
                break
            }
        } catch {
            // Ignore malformed frames; the connection stays alive.
        }
    }

    // MARK: - Room state helpers

    private func applyRoomState(_ state: LTRoomState, loadPlayback: Bool) {
        room = state
        lastRevision = max(lastRevision, state.revision)
        pendingJoinRequests = []
        pendingSuggestions = []
        if loadPlayback {
            applySnapshotToPlayer(state)
        }
    }

    private func applySnapshotToPlayer(_ state: LTRoomState) {
        let canonicalQueue: [Song] = canonicalUpcoming(from: state).map(\.song)
        guard let track = state.currentTrack else {
            guestNeedsQueueSync = true
            Task { @MainActor in
                PlaybackEngine.shared.remotePause()
                PlaybackEngine.shared.remoteSetQueue(current: nil, upcoming: canonicalQueue)
            }
            return
        }
        let positionMs = positionAtServerTime(position: state.position, lastUpdate: state.lastUpdate, isPlaying: state.isPlaying)
        pendingBufferTrackId = track.id
        guestPendingPlayAfterLoad = false
        guestPendingSeekMs = nil
        guestNeedsQueueSync = false
        let autoPlay = state.isPlaying
        let startPosition = Double(max(0, positionMs)) / 1000.0
        let songs = [track.song] + canonicalQueue
        let syncVolume = AppSettings.shared.listenTogetherSyncVolume
        let volume = state.volume
        Task { @MainActor in
            PlaybackEngine.shared.remoteLoad(song: track.song, queue: songs, autoPlay: autoPlay, position: startPosition)
            if syncVolume {
                PlaybackEngine.shared.remoteSetVolume(volume)
            }
        }
    }

    private func canonicalUpcoming(from state: LTRoomState) -> [LTTrackInfo] {
        var seen = Set<String>()
        var result: [LTTrackInfo] = []
        if let currentId = state.currentTrack?.id { seen.insert(currentId) }
        for track in state.queue where seen.insert(track.id).inserted {
            result.append(track)
        }
        return result
    }

    private func positionAtServerTime(position: Int64, lastUpdate: Int64, isPlaying: Bool) -> Int64 {
        guard isPlaying, lastUpdate > 0 else { return position }
        let now = serverClock.nowMs()
        return position + max(0, now - lastUpdate)
    }

    private func startSyncLoop() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 400_000_000)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.syncTick()
                }
            }
        }
    }

    private func syncTick() {
        guard connectionState == .connected, let room else { return }
        switch role {
        case .host:
            hostTick(room)
        case .guest:
            guestTick(room)
        case .none:
            break
        }
    }

    // MARK: - Host sync

    private func hostTick(_ room: LTRoomState) {
        let engine = PlaybackEngine.shared
        guard let song = engine.currentSong else { return }
        let track = LTTrackInfo(song: song)
        let now = serverClock.nowMs()
        let positionMs = Int64((engine.currentTime * 1000).rounded())
        let playing = engine.isPlaying
        var local = room

        if lastSentTrackId != track.id {
            let upcoming = engine.upcomingSongs.map { LTTrackInfo(song: $0) }
            let queueIds = upcoming.map(\.id)
            sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(
                action: "change_track",
                trackId: track.id,
                position: positionMs,
                trackInfo: track,
                queue: upcoming,
                queueTitle: engine.queueTitle
            ))
            lastSentTrackId = track.id
            lastSentIsPlaying = false
            lastSentPositionMs = positionMs
            lastSentAtServerMs = now
            lastSentQueueIds = queueIds
            lastRevision += 1

            local.currentTrack = track
            local.isPlaying = false
            local.position = positionMs
            local.lastUpdate = now
            local.queue = upcoming
            local.revision = lastRevision
            self.room = local

            if playing {
                sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(
                    action: "play",
                    trackId: track.id,
                    position: positionMs
                ))
                lastSentIsPlaying = true
                local.isPlaying = true
                local.lastUpdate = now
                self.room = local
            }
        } else {
            if playing != lastSentIsPlaying {
                sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(
                    action: playing ? "play" : "pause",
                    trackId: track.id,
                    position: positionMs
                ))
                lastSentIsPlaying = playing
                lastSentPositionMs = positionMs
                lastSentAtServerMs = now
                lastRevision += 1
                local.isPlaying = playing
                local.position = positionMs
                local.lastUpdate = now
                local.revision = lastRevision
                self.room = local
            } else if playing {
                let expected = lastSentPositionMs + max(0, now - lastSentAtServerMs)
                if abs(positionMs - expected) > 1500 {
                    sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(
                        action: "seek",
                        trackId: track.id,
                        position: positionMs
                    ))
                    lastSentPositionMs = positionMs
                    lastSentAtServerMs = now
                    lastRevision += 1
                    local.position = positionMs
                    local.lastUpdate = now
                    local.revision = lastRevision
                    self.room = local
                }
            }

            let upcoming = engine.upcomingSongs.map { LTTrackInfo(song: $0) }
            let queueIds = upcoming.map(\.id)
            if queueIds != lastSentQueueIds {
                sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(action: "queue_clear", trackId: track.id))
                for trackInfo in upcoming {
                    sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(action: "queue_add", trackInfo: trackInfo))
                }
                lastSentQueueIds = queueIds
                local.queue = upcoming
                self.room = local
            }
        }

        if AppSettings.shared.listenTogetherSyncVolume, abs(engine.volume - lastSentVolume) > 0.02 {
            let value = Float(min(max(engine.volume, 0), 1))
            sendEnvelope("playback_action", payload: LTProto.encodePlaybackAction(action: "set_volume", volume: value))
            lastSentVolume = engine.volume
            local.volume = engine.volume
            self.room = local
        }
    }

    // MARK: - Guest sync

    private func guestTick(_ room: LTRoomState) {
        let engine = PlaybackEngine.shared

        if let pendingId = pendingBufferTrackId {
            if engine.currentSong?.videoId == pendingId && !engine.isLoading {
                sendEnvelope("buffer_ready", payload: LTProto.encodeBufferReady(trackId: pendingId))
                pendingBufferTrackId = nil
                if guestPendingPlayAfterLoad {
                    let targetMs = guestPendingSeekMs ?? 0
                    guestPendingPlayAfterLoad = false
                    guestPendingSeekMs = nil
                    Task { @MainActor in
                        PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, targetMs)) / 1000.0)
                        PlaybackEngine.shared.remotePlay()
                    }
                }
            }
            return
        }

        if guestNeedsQueueSync {
            guestNeedsQueueSync = false
            let upcoming = canonicalUpcoming(from: room).map(\.song)
            let queueMatches = engine.upcomingSongs.map(\.videoId) == upcoming.map(\.videoId)
            if !queueMatches {
                Task { @MainActor in
                    PlaybackEngine.shared.remoteSetQueue(current: PlaybackEngine.shared.currentSong, upcoming: upcoming)
                }
            }
        }

        guard let track = room.currentTrack else { return }
        if engine.currentSong?.videoId != track.id {
            pendingBufferTrackId = track.id
            applySnapshotToPlayer(room)
            return
        }
        if engine.isLoading {
            return
        }

        let expectedMs = positionAtServerTime(position: room.position, lastUpdate: room.lastUpdate, isPlaying: room.isPlaying)
        let localMs = Int64((engine.currentTime * 1000).rounded())

        if room.isPlaying != engine.isPlaying {
            if room.isPlaying {
                Task { @MainActor in
                    PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, expectedMs)) / 1000.0)
                    PlaybackEngine.shared.remotePlay()
                }
            } else {
                Task { @MainActor in
                    PlaybackEngine.shared.remotePause()
                }
            }
        } else if room.isPlaying, abs(expectedMs - localMs) > 1200 {
            Task { @MainActor in
                PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, expectedMs)) / 1000.0)
            }
        }
    }

    private func handlePlaybackAction(_ action: LTPlaybackAction) {
        let engine = PlaybackEngine.shared
        let now = serverClock.nowMs()
        let isQueueAction = action.action == "queue_clear" || action.action == "queue_add"
            || action.action == "queue_remove" || action.action == "sync_queue"

        if role == .host && !isQueueAction { return }
        if role == .host && isQueueAction {
            // Host already applied its own queue changes locally; only track the room view.
            return
        }

        let basePosition = action.position ?? 0
        let serverTime = action.serverTime ?? now

        switch action.action {
        case "play":
            let adjusted = basePosition + max(0, now - serverTime)
            if let targetId = action.trackId, engine.currentSong?.videoId != targetId {
                let info = action.trackInfo ?? (room?.currentTrack?.id == targetId ? room?.currentTrack : nil)
                guard let info else {
                    requestSync()
                    return
                }
                applyGuestTrackChange(info: info, queue: action.queue, positionMs: adjusted, autoPlay: true)
            } else if engine.currentSong == nil, let info = action.trackInfo ?? room?.currentTrack {
                applyGuestTrackChange(info: info, queue: action.queue, positionMs: adjusted, autoPlay: true)
            } else if engine.isLoading || pendingBufferTrackId != nil {
                guestPendingPlayAfterLoad = true
                guestPendingSeekMs = adjusted
            } else {
                Task { @MainActor in
                    PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, adjusted)) / 1000.0)
                    PlaybackEngine.shared.remotePlay()
                }
            }
            updateGuestRoom(track: action.trackInfo, isPlaying: true, position: basePosition, lastUpdate: serverTime, queue: action.queue)

        case "pause":
            if engine.isLoading || pendingBufferTrackId != nil {
                guestPendingPlayAfterLoad = false
                guestPendingSeekMs = basePosition
                Task { @MainActor in
                    PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, basePosition)) / 1000.0)
                }
            } else {
                Task { @MainActor in
                    PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, basePosition)) / 1000.0)
                    PlaybackEngine.shared.remotePause()
                }
            }
            updateGuestRoom(track: nil, isPlaying: false, position: basePosition, lastUpdate: serverTime, queue: nil)

        case "seek":
            let targetMs = basePosition + ((room?.isPlaying ?? false) ? max(0, now - serverTime) : 0)
            Task { @MainActor in
                PlaybackEngine.shared.remoteSeek(toSeconds: Double(max(0, targetMs)) / 1000.0)
            }
            updateGuestRoom(track: nil, isPlaying: nil, position: basePosition, lastUpdate: serverTime, queue: nil)

        case "change_track":
            if let info = action.trackInfo {
                applyGuestTrackChange(info: info, queue: action.queue, positionMs: basePosition, autoPlay: false)
            } else {
                requestSync()
            }

        case "skip_next":
            Task { @MainActor in PlaybackEngine.shared.remoteNext() }
        case "skip_prev":
            Task { @MainActor in PlaybackEngine.shared.remotePrevious() }

        case "queue_clear":
            let upcoming: [Song] = []
            guestNeedsQueueSync = true
            Task { @MainActor in
                PlaybackEngine.shared.remoteSetQueue(current: PlaybackEngine.shared.currentSong, upcoming: upcoming)
            }
            if var current = room {
                current.queue = []
                room = current
            }

        case "queue_add":
            if let info = action.trackInfo {
                let currentId = engine.currentSong?.videoId
                if info.id != currentId {
                    Task { @MainActor in PlaybackEngine.shared.remoteAppendUpcoming(info.song) }
                }
                if var current = room, !current.queue.contains(where: { $0.id == info.id }), info.id != currentId {
                    current.queue.append(info)
                    room = current
                }
            }

        case "queue_remove":
            if let trackId = action.trackId {
                Task { @MainActor in PlaybackEngine.shared.remoteRemoveUpcoming(videoId: trackId) }
                if var current = room {
                    current.queue.removeAll { $0.id == trackId }
                    room = current
                }
            }

        case "sync_queue":
            let upcoming = action.queue.filter { $0.id != engine.currentSong?.videoId }
            Task { @MainActor in
                PlaybackEngine.shared.remoteSetQueue(current: PlaybackEngine.shared.currentSong, upcoming: upcoming.map(\.song))
            }
            if var current = room {
                current.queue = upcoming
                room = current
            }

        case "set_volume":
            if let value = action.volume, AppSettings.shared.listenTogetherSyncVolume {
                let volume = Double(value)
                Task { @MainActor in PlaybackEngine.shared.remoteSetVolume(volume) }
                if var current = room {
                    current.volume = volume
                    room = current
                }
            }

        default:
            break
        }
    }

    private func applyGuestTrackChange(info: LTTrackInfo, queue: [LTTrackInfo]?, positionMs: Int64, autoPlay: Bool) {
        var upcomingSource = queue ?? []
        if upcomingSource.isEmpty, let existingQueue = room?.queue {
            upcomingSource = existingQueue
        }
        var seen = Set<String>([info.id])
        var upcoming: [LTTrackInfo] = []
        for track in upcomingSource where seen.insert(track.id).inserted {
            upcoming.append(track)
        }
        pendingBufferTrackId = info.id
        guestPendingPlayAfterLoad = false
        guestPendingSeekMs = nil
        guestNeedsQueueSync = false

        let songs = [info.song] + upcoming.map(\.song)
        let startPosition = autoPlay ? Double(max(0, positionMs)) / 1000.0 : 0
        Task { @MainActor in
            PlaybackEngine.shared.remoteLoad(song: info.song, queue: songs, autoPlay: autoPlay, position: startPosition)
        }
        updateGuestRoom(track: info, isPlaying: autoPlay, position: positionMs, lastUpdate: serverClock.nowMs(), queue: upcoming)
    }

    private func updateGuestRoom(
        track: LTTrackInfo?,
        isPlaying: Bool?,
        position: Int64,
        lastUpdate: Int64,
        queue: [LTTrackInfo]?
    ) {
        guard var current = room else { return }
        if let track { current.currentTrack = track }
        if let isPlaying { current.isPlaying = isPlaying }
        current.position = position
        current.lastUpdate = lastUpdate
        if let queue {
            let trackId = current.currentTrack?.id
            var seen = Set<String>()
            if let trackId { seen.insert(trackId) }
            current.queue = queue.filter { seen.insert($0.id).inserted }
        }
        room = current
    }
}
