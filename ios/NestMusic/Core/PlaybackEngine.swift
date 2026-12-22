//
//  PlaybackEngine.swift
//  Nest Music
//
//  Observable playback engine around AVPlayer: queue, shuffle, repeat, radio
//  autoplay, synced lyrics, offline files, sleep timer and lock-screen controls.
//

import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit

enum RepeatMode: String, CaseIterable {
    case off
    case all
    case one

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    var iconName: String {
        switch self {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    var label: String {
        switch self {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }
}

final class PlaybackEngine: ObservableObject {
    static let shared = PlaybackEngine()

    @Published private(set) var currentSong: Song?
    @Published private(set) var queue: [Song] = []
    @Published private(set) var currentIndex = 0
    @Published private(set) var queueTitle: String?
    @Published private(set) var isPlaying = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lyrics: Lyrics?
    @Published private(set) var isLoadingLyrics = false
    @Published private(set) var isShuffled = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var sleepTimerEnd: Date?
    @Published private(set) var isLocked = false
    @Published var volume: Double = 1.0 {
        didSet {
            let clamped = min(max(volume, 0), 1)
            player.volume = Float(clamped)
            UserDefaults.standard.set(clamped, forKey: "nest.playerVolume")
        }
    }

    let player = AVPlayer()

    private var originalQueue: [Song] = []
    private var cancellables = Set<AnyCancellable>()
    private var timeObserver: Any?
    private var loadTask: Task<Void, Never>?
    private var radioTask: Task<Void, Never>?
    private var lyricsTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var listenedAccumulator: Double = 0
    private var lastNowPlayingSecond: Int = -1
    private var nowPlayingArtworkId: String?

    private init() {
        configureAudioSession()
        configureAudioSessionObservers()
        configureRemoteCommands()
        configurePlayerObservers()
        player.volume = Float(volume)

        let savedVolume = UserDefaults.standard.object(forKey: "nest.playerVolume") as? Double
        if let savedVolume {
            volume = min(max(savedVolume, 0), 1)
        }
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
    }

    // MARK: - Setup

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
        try? session.setActive(true)
    }

    private func configureAudioSessionObservers() {
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self,
                      let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                switch type {
                case .began:
                    self.player.pause()
                case .ended:
                    let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
                    if options.contains(.shouldResume) && !self.isLocked {
                        self.player.play()
                    }
                @unknown default:
                    break
                }
            }
            .store(in: &cancellables)
    }

    private func configurePlayerObservers() {
        player.publisher(for: \.timeControlStatus)
            .receive(on: RunLoop.main)
            .sink { [weak self] status in
                guard let self else { return }
                let playing = status == .playing
                if self.isPlaying != playing {
                    self.isPlaying = playing
                }
                self.updateNowPlayingInfo()
            }
            .store(in: &cancellables)

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            self?.handleTimeUpdate(time)
        }

        NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.isLocked {
                    self.player.pause()
                } else {
                    self.advance(auto: true)
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.errorMessage == nil else { return }
                self.errorMessage = "Could not play this track. Try again."
                self.isPlaying = false
                self.updateNowPlayingInfo()
            }
            .store(in: &cancellables)
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            guard let self, !self.isLocked else { return .commandFailed }
            self.playFromRemoteControl()
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self, !self.isLocked else { return .commandFailed }
            self.player.pause()
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self, !self.isLocked else { return .commandFailed }
            self.togglePlayPause()
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            guard let self, !self.isLocked else { return .commandFailed }
            self.next()
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            guard let self, !self.isLocked else { return .commandFailed }
            self.previous()
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, !self.isLocked,
                  let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self.seek(toSeconds: event.positionTime)
            return .success
        }
    }

    // MARK: - Public state helpers

    var canGoNext: Bool {
        currentIndex + 1 < queue.count || (repeatMode == .all && !queue.isEmpty)
    }

    var canGoPrevious: Bool {
        currentIndex > 0 || (repeatMode == .all && !queue.isEmpty) || currentTime > 3
    }

    var upcomingSongs: [Song] {
        guard currentIndex + 1 < queue.count else { return [] }
        return Array(queue[(currentIndex + 1)...])
    }

    // MARK: - Intents

    /// Play one song. With Auto radio enabled (default), the radio queue is
    /// fetched in the background and appended, like Android's YouTubeQueue.radio.
    func play(_ song: Song) {
        guard !isLocked else { return }
        radioTask?.cancel()
        originalQueue = [song]
        queue = [song]
        currentIndex = 0
        queueTitle = song.title
        currentSong = song
        loadCurrent(autoPlay: true)

        guard AppSettings.shared.autoRadioQueue else { return }
        let seedId = song.videoId
        radioTask = Task { [weak self] in
            guard let more = try? await InnerTubeClient.shared.next(videoId: seedId), !more.isEmpty else { return }
            if Task.isCancelled { return }
            await MainActor.run {
                guard let self, self.queue.contains(where: { $0.videoId == seedId }) else { return }
                var seen = Set(self.queue.map(\.videoId))
                var additions: [Song] = []
                for candidate in more where seen.insert(candidate.videoId).inserted {
                    additions.append(candidate)
                }
                guard !additions.isEmpty else { return }
                self.originalQueue.append(contentsOf: additions)
                if self.isShuffled {
                    self.queue.append(contentsOf: additions.shuffled())
                } else {
                    self.queue.append(contentsOf: additions)
                }
            }
        }
    }

    /// Play an explicit list (album, playlist, shelf, liked songs, ...).
    func play(songs: [Song], startingAt index: Int = 0, title: String? = nil) {
        guard !isLocked, !songs.isEmpty else { return }
        radioTask?.cancel()
        radioTask = nil
        let safeIndex = min(max(index, 0), songs.count - 1)
        originalQueue = songs
        queue = songs
        currentIndex = safeIndex
        queueTitle = title
        currentSong = songs[safeIndex]
        if isShuffled {
            shuffleQueuePreservingCurrent()
        }
        loadCurrent(autoPlay: true)
    }

    /// Start an explicit list in shuffle mode (playlists, albums, liked songs).
    func shufflePlay(songs: [Song], title: String? = nil) {
        guard !isLocked, !songs.isEmpty else { return }
        radioTask?.cancel()
        radioTask = nil
        originalQueue = songs
        isShuffled = true
        queue = songs.shuffled()
        currentIndex = 0
        queueTitle = title
        currentSong = queue[0]
        loadCurrent(autoPlay: true)
    }

    func togglePlayPause() {
        guard !isLocked else { return }
        if player.timeControlStatus == .playing || player.timeControlStatus == .waitingToPlayAtSpecifiedRate {
            player.pause()
        } else {
            playFromRemoteControl()
        }
    }

    private func playFromRemoteControl() {
        if player.currentItem == nil {
            retry()
            return
        }
        if duration > 0 && currentTime >= duration - 0.5 {
            player.seek(to: .zero)
            currentTime = 0
            progress = 0
        }
        player.play()
    }

    func next() {
        guard !isLocked else { return }
        advance(auto: false)
    }

    func previous() {
        guard !isLocked else { return }
        if currentTime > 3 {
            seek(toSeconds: 0)
            return
        }
        guard !queue.isEmpty else { return }
        if currentIndex > 0 {
            currentIndex -= 1
        } else if repeatMode == .all {
            currentIndex = max(0, queue.count - 1)
        } else {
            seek(toSeconds: 0)
            return
        }
        currentSong = queue[currentIndex]
        loadCurrent(autoPlay: true)
    }

    private func advance(auto: Bool) {
        guard !queue.isEmpty else { return }
        if repeatMode == .one && auto {
            player.seek(to: .zero)
            currentTime = 0
            progress = 0
            player.play()
            return
        }
        if currentIndex + 1 < queue.count {
            currentIndex += 1
            currentSong = queue[currentIndex]
            loadCurrent(autoPlay: true)
        } else if repeatMode == .all {
            currentIndex = 0
            currentSong = queue[currentIndex]
            loadCurrent(autoPlay: true)
        } else if auto {
            isPlaying = false
            progress = 1
            updateNowPlayingInfo()
        }
    }

    func jump(to index: Int) {
        guard !isLocked, queue.indices.contains(index) else { return }
        currentIndex = index
        currentSong = queue[index]
        loadCurrent(autoPlay: true)
    }

    func removeFromQueue(at offsets: IndexSet) {
        guard !isLocked else { return }
        var removedBeforeCurrent = 0
        for offset in offsets.sorted(by: >) {
            guard queue.indices.contains(offset), offset != currentIndex else { continue }
            if offset < currentIndex { removedBeforeCurrent += 1 }
            let removed = queue.remove(at: offset)
            originalQueue.removeAll { $0.videoId == removed.videoId }
        }
        currentIndex -= removedBeforeCurrent
        currentIndex = min(max(currentIndex, 0), max(queue.count - 1, 0))
    }

    /// Queue a song right after the current one.
    func playNext(_ song: Song) {
        guard !isLocked, !queue.isEmpty else {
            play(song)
            return
        }
        let insertAt = min(currentIndex + 1, queue.count)
        queue.insert(song, at: insertAt)
        if !originalQueue.contains(where: { $0.videoId == song.videoId }) {
            originalQueue.append(song)
        }
    }

    /// Append a song to the end of the queue.
    func addToQueue(_ song: Song) {
        guard !isLocked else {
            play(song)
            return
        }
        if queue.isEmpty {
            play(song)
            return
        }
        queue.append(song)
        originalQueue.append(song)
    }

    func seek(toFraction fraction: Double) {
        guard !isLocked else { return }
        applySeek(seconds: duration * min(max(fraction, 0), 1))
    }

    func seek(toSeconds seconds: Double) {
        guard !isLocked else { return }
        applySeek(seconds: seconds)
    }

    private func applySeek(seconds: Double) {
        guard seconds.isFinite else { return }
        let clamped = min(max(seconds, 0), duration > 0 ? duration : seconds)
        currentTime = clamped
        progress = duration > 0 ? clamped / duration : 0
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            DispatchQueue.main.async {
                self?.updateNowPlayingInfo()
            }
        }
    }

    func retry() {
        guard !isLocked, currentSong != nil else { return }
        loadCurrent(autoPlay: true, startAt: currentTime > 0 ? currentTime : nil)
    }

    func toggleShuffle() {
        guard !isLocked else { return }
        isShuffled.toggle()
        if isShuffled {
            shuffleQueuePreservingCurrent()
        } else {
            restoreOriginalQueue()
        }
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next
    }

    private func shuffleQueuePreservingCurrent() {
        guard let current = currentSong else {
            queue = originalQueue.shuffled()
            currentIndex = 0
            return
        }
        let rest = originalQueue.filter { $0.videoId != current.videoId }.shuffled()
        queue = [current] + rest
        currentIndex = 0
    }

    private func restoreOriginalQueue() {
        guard let current = currentSong,
              let index = originalQueue.firstIndex(where: { $0.videoId == current.videoId }) else {
            queue = originalQueue
            currentIndex = 0
            return
        }
        queue = originalQueue
        currentIndex = index
    }

    // MARK: - Sleep timer

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        sleepTask = nil
        guard let minutes, minutes > 0 else {
            sleepTimerEnd = nil
            return
        }
        sleepTimerEnd = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self else { return }
                self.player.pause()
                self.sleepTimerEnd = nil
                self.sleepTask = nil
            }
        }
    }

    // MARK: - Loading and time updates

    private func loadCurrent(autoPlay: Bool, startAt: Double? = nil) {
        guard let song = currentSong else { return }
        let songId = song.videoId
        loadTask?.cancel()
        lyricsTask?.cancel()
        listenedAccumulator = 0
        lastNowPlayingSecond = -1
        isLoading = true
        errorMessage = nil
        lyrics = nil
        isLoadingLyrics = false
        currentTime = startAt ?? 0
        let knownDuration = song.durationSeconds ?? 0
        duration = knownDuration
        progress = (knownDuration > 0 && startAt != nil) ? min(max((startAt ?? 0) / knownDuration, 0), 1) : 0
        updateNowPlayingInfo()

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let localURL: URL? = await MainActor.run { DownloadStore.shared.localURL(for: song) }
                let url: URL
                if let localURL {
                    url = localURL
                } else {
                    url = try await InnerTubeClient.shared.streamURL(for: song.videoId)
                }
                try Task.checkCancellation()

                await MainActor.run {
                    guard self.currentSong?.videoId == songId else { return }
                    let item = AVPlayerItem(url: url)
                    self.player.replaceCurrentItem(with: item)
                    self.player.volume = Float(self.volume)
                    if let startAt, startAt > 0 {
                        self.player.seek(
                            to: CMTime(seconds: startAt, preferredTimescale: 600),
                            toleranceBefore: .zero,
                            toleranceAfter: .zero
                        )
                    }
                    self.isLoading = false
                    if autoPlay {
                        self.player.play()
                        LibraryStore.shared.recordPlay(song)
                    }
                    self.updateNowPlayingInfo()
                    self.fetchLyrics(for: song)
                }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    guard self.currentSong?.videoId == songId else { return }
                    self.isLoading = false
                    self.isPlaying = false
                    self.errorMessage = error.localizedDescription
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    private func fetchLyrics(for song: Song) {
        lyricsTask?.cancel()
        isLoadingLyrics = true
        lyricsTask = Task { [weak self] in
            let result = await LyricsService.fetch(for: song)
            if Task.isCancelled { return }
            await MainActor.run {
                guard let self, self.currentSong?.videoId == song.videoId else { return }
                self.lyrics = result
                self.isLoadingLyrics = false
            }
        }
    }

    private func handleTimeUpdate(_ time: CMTime) {
        guard currentSong != nil else { return }
        let seconds = time.seconds
        guard seconds.isFinite else { return }
        let itemDuration = player.currentItem?.duration.seconds ?? 0
        if itemDuration.isFinite && itemDuration > 0 {
            duration = itemDuration
        }
        currentTime = max(0, seconds)
        progress = duration > 0 ? min(max(seconds / duration, 0), 1) : 0

        if player.timeControlStatus == .playing {
            listenedAccumulator += 0.5
            if listenedAccumulator >= 10, let song = currentSong {
                let chunk = listenedAccumulator
                listenedAccumulator = 0
                Task { @MainActor in
                    LibraryStore.shared.addListeningTime(song, seconds: chunk)
                }
            }
        }

        let wholeSecond = Int(seconds)
        if wholeSecond != lastNowPlayingSecond {
            lastNowPlayingSecond = wholeSecond
            updateNowPlayingInfo()
        }
    }

    // MARK: - Now Playing / lock screen

    private func updateNowPlayingInfo() {
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        if let song = currentSong {
            info[MPMediaItemPropertyTitle] = song.title
            info[MPMediaItemPropertyArtist] = song.subtitle
            info[MPMediaItemPropertyAlbumTitle] = song.album?.name ?? ""
            info[MPMediaItemPropertyPlaybackDuration] = duration
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
            info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
            info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0
        } else {
            info[MPNowPlayingInfoPropertyPlaybackRate] = 0.0
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        guard let song = currentSong,
              nowPlayingArtworkId != song.videoId,
              let url = song.artworkURL(maxDimension: 600) else { return }
        nowPlayingArtworkId = song.videoId
        Task { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data) else { return }
            await MainActor.run {
                guard let self, self.currentSong?.videoId == song.videoId else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                info[MPMediaItemPropertyArtwork] = artwork
                MPNowPlayingInfoCenter.default().nowPlayingInfo = info
            }
        }
    }

    // MARK: - Listen Together remote control

    /// Guests are locked out of local transport changes; the host drives playback.
    func setLocked(_ locked: Bool) {
        isLocked = locked
    }

    func remoteLoad(song: Song, queue newQueue: [Song], autoPlay: Bool, position: Double) {
        let cleanQueue = (newQueue.isEmpty ? [song] : newQueue).filter { !$0.videoId.isEmpty }
        let merged: [Song]
        if cleanQueue.contains(where: { $0.videoId == song.videoId }) {
            merged = cleanQueue
        } else {
            merged = [song] + cleanQueue
        }
        radioTask?.cancel()
        radioTask = nil
        currentSong = song
        originalQueue = merged
        queue = merged
        currentIndex = merged.firstIndex(where: { $0.videoId == song.videoId }) ?? 0
        loadCurrent(autoPlay: autoPlay, startAt: max(0, position))
    }

    func remotePlay() {
        guard currentSong != nil else { return }
        if player.currentItem == nil {
            loadCurrent(autoPlay: true, startAt: currentTime > 0 ? currentTime : nil)
            return
        }
        player.play()
    }

    func remotePause() {
        player.pause()
    }

    func remoteSeek(toSeconds seconds: Double) {
        applySeek(seconds: seconds)
    }

    func remoteNext() {
        advance(auto: false)
    }

    func remotePrevious() {
        guard !queue.isEmpty else { return }
        if currentIndex > 0 {
            currentIndex -= 1
            currentSong = queue[currentIndex]
            loadCurrent(autoPlay: true)
        }
    }

    func remoteSetQueue(current: Song?, upcoming: [Song]) {
        guard let current else {
            return
        }
        let merged = [current] + upcoming.filter { $0.videoId != current.videoId }
        originalQueue = merged
        queue = merged
        currentIndex = 0
    }

    func remoteAppendUpcoming(_ song: Song) {
        guard currentSong?.videoId != song.videoId else { return }
        if queue.isEmpty {
            queue = [song]
            originalQueue = [song]
            return
        }
        guard !queue.contains(where: { $0.videoId == song.videoId }) else { return }
        queue.append(song)
        originalQueue.append(song)
    }

    func remoteRemoveUpcoming(videoId: String) {
        guard let index = queue.firstIndex(where: { $0.videoId == videoId }), index != currentIndex else { return }
        queue.remove(at: index)
        originalQueue.removeAll { $0.videoId == videoId }
        if index < currentIndex { currentIndex -= 1 }
    }

    func remoteSetVolume(_ value: Double) {
        volume = min(max(value, 0), 1)
    }
}
