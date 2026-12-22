//
//  DownloadStore.swift
//  Nest Music
//
//  Offline audio downloads stored in Application Support. The player checks this
//  store before resolving a network stream, so saved tracks play without data.
//

import Combine
import Foundation

struct DownloadedTrack: Codable, Identifiable, Hashable {
    let song: Song
    let fileName: String
    let downloadedAt: Date
    var id: String { song.videoId }
}

@MainActor
final class DownloadStore: ObservableObject {
    static let shared = DownloadStore()

    @Published private(set) var downloads: [String: DownloadedTrack] = [:]
    @Published private(set) var progress: [String: Double] = [:]
    @Published private(set) var errors: [String: String] = [:]

    private let directoryURL: URL
    private let audioDirectoryURL: URL
    private var indexURL: URL { directoryURL.appendingPathComponent("downloads.json") }
    private var tasks: [String: Task<Void, Never>] = [:]

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        directoryURL = base.appendingPathComponent("NestMusic", isDirectory: true)
        audioDirectoryURL = directoryURL.appendingPathComponent("Audio", isDirectory: true)
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let list = try? JSONDecoder().decode([DownloadedTrack].self, from: data) else {
            return
        }
        var map: [String: DownloadedTrack] = [:]
        for track in list {
            let fileURL = audioDirectoryURL.appendingPathComponent(track.fileName)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                map[track.song.videoId] = track
            }
        }
        downloads = map
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(Array(downloads.values))
            try data.write(to: indexURL, options: .atomic)
        } catch {
            // Keep the in-memory state usable even if the index cannot be saved.
        }
    }

    var downloadedSongs: [Song] {
        downloads.values
            .sorted { $0.downloadedAt > $1.downloadedAt }
            .map(\.song)
    }

    func localURL(for song: Song) -> URL? {
        guard let track = downloads[song.videoId] else { return nil }
        let fileURL = audioDirectoryURL.appendingPathComponent(track.fileName)
        return FileManager.default.fileExists(atPath: fileURL.path) ? fileURL : nil
    }

    func isDownloaded(_ song: Song) -> Bool {
        localURL(for: song) != nil
    }

    func isDownloading(_ song: Song) -> Bool {
        progress[song.videoId] != nil
    }

    func downloadProgress(for song: Song) -> Double? {
        progress[song.videoId]
    }

    func download(_ song: Song) {
        guard !isDownloaded(song), tasks[song.videoId] == nil else { return }
        errors[song.videoId] = nil
        progress[song.videoId] = 0.05

        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let remoteURL = try await InnerTubeClient.shared.streamURL(for: song.videoId)
                self.updateProgress(song.videoId, 0.2)

                let (temporaryURL, response) = try await URLSession.shared.download(from: remoteURL)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    throw InnerTubeError.invalidResponse
                }
                try Task.checkCancellation()

                self.updateProgress(song.videoId, 0.9)
                try FileManager.default.createDirectory(at: self.audioDirectoryURL, withIntermediateDirectories: true)

                let ext = Self.fileExtension(for: remoteURL)
                let fileName = "\(song.videoId).\(ext)"
                let destination = self.audioDirectoryURL.appendingPathComponent(fileName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                self.downloads[song.videoId] = DownloadedTrack(song: song, fileName: fileName, downloadedAt: Date())
                self.progress[song.videoId] = nil
                self.tasks[song.videoId] = nil
                self.persist()
            } catch {
                if !Task.isCancelled {
                    self.progress[song.videoId] = nil
                    self.errors[song.videoId] = error.localizedDescription
                }
                self.tasks[song.videoId] = nil
            }
        }
        tasks[song.videoId] = task
    }

    private func updateProgress(_ id: String, _ value: Double) {
        guard progress[id] != nil else { return }
        progress[id] = value
    }

    private static func fileExtension(for url: URL) -> String {
        let absolute = url.absoluteString.lowercased()
        if absolute.contains("mime=audio%2fmp4") || absolute.contains("mime=audio/mp4") {
            return "m4a"
        }
        if absolute.contains("mime=audio%2fwebm") || absolute.contains("mime=audio/webm") {
            return "webm"
        }
        let ext = url.pathExtension.lowercased()
        if ["m4a", "mp4", "webm", "mp3", "aac"].contains(ext) {
            return ext
        }
        return "m4a"
    }

    func cancelDownload(_ song: Song) {
        tasks[song.videoId]?.cancel()
        tasks[song.videoId] = nil
        progress[song.videoId] = nil
    }

    func delete(_ song: Song) {
        cancelDownload(song)
        guard let track = downloads.removeValue(forKey: song.videoId) else { return }
        let fileURL = audioDirectoryURL.appendingPathComponent(track.fileName)
        try? FileManager.default.removeItem(at: fileURL)
        errors[song.videoId] = nil
        persist()
    }

    func deleteAll() {
        for (_, track) in downloads {
            tasks[track.song.videoId]?.cancel()
            let fileURL = audioDirectoryURL.appendingPathComponent(track.fileName)
            try? FileManager.default.removeItem(at: fileURL)
        }
        tasks.removeAll()
        progress.removeAll()
        errors.removeAll()
        downloads.removeAll()
        persist()
    }

    var totalBytes: Int64 {
        downloads.values.reduce(Int64(0)) { partial, track in
            let fileURL = audioDirectoryURL.appendingPathComponent(track.fileName)
            let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
            return partial + Int64(values?.fileSize ?? 0)
        }
    }

    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: totalBytes)
    }
}
