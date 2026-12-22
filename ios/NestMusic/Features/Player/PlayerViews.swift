//
//  PlayerViews.swift
//  Nest Music
//
//  Floating capsule mini player, full Now Playing screen (Nest and Apple Music
//  styles), queue sheet, lyrics, sleep timer, likes and downloads.
//

import SwiftUI
import UIKit

// MARK: - Mini player

struct MiniPlayerView: View {
    let onExpand: () -> Void

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.nestColors) private var colors

    var body: some View {
        if let song = engine.currentSong {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button(action: onExpand) {
                        HStack(spacing: 10) {
                            ArtworkView(url: song.thumbnail, cornerRadius: 8, maxDimension: 200)
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(song.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(colors.onSurface)
                                    .lineLimit(1)
                                Text(engine.isLocked ? "Listen Together • \(song.subtitle)" : song.subtitle)
                                    .font(.caption)
                                    .foregroundColor(colors.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open now playing")

                    Button {
                        engine.togglePlayPause()
                    } label: {
                        ZStack {
                            Circle().fill(colors.primary)
                            if engine.isLoading {
                                ProgressView()
                                    .tint(colors.onPrimary)
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: engine.isLocked ? "lock.fill" : (engine.isPlaying ? "pause.fill" : "play.fill"))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(colors.onPrimary)
                            }
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.plain)
                    .disabled(engine.isLoading || engine.isLocked)
                    .accessibilityLabel(engine.isPlaying ? "Pause" : "Play")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(colors.outlineVariant)
                        Capsule()
                            .fill(colors.primary)
                            .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(min(max(engine.progress, 0), 1)))))
                    }
                }
                .frame(height: 2)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
            .background(backgroundView)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(colors.outlineVariant.opacity(0.7), lineWidth: 0.8)
            )
            .shadow(color: Color.black.opacity(colors.isDark ? 0.5 : 0.16), radius: 14, x: 0, y: 6)
        }
    }

    @ViewBuilder
    private var backgroundView: some View {
        if settings.liquidGlass {
            Rectangle().fill(.ultraThinMaterial)
        } else {
            Rectangle().fill(colors.surfaceContainerHigh)
        }
    }
}

// MARK: - Now Playing

struct NowPlayingView: View {
    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadStore
    @Environment(\.nestColors) private var colors
    @Environment(\.dismiss) private var dismiss

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var dragValue: Double?
    @State private var playlistPickerSong: Song?

    var body: some View {
        ZStack {
            backdrop

            VStack(spacing: 0) {
                topBar

                if engine.isLocked {
                    lockedBanner
                }

                if let song = engine.currentSong {
                    if showLyrics {
                        LyricsPane(engine: engine)
                            .padding(.horizontal, 22)
                            .frame(maxHeight: .infinity)
                    } else {
                        artworkArea(song)
                            .frame(maxHeight: .infinity)
                    }

                    if let error = engine.errorMessage {
                        errorBanner(error)
                    }

                    infoRow(song)
                    progressArea
                    controls
                    bottomBar

                    if let end = engine.sleepTimerEnd {
                        Text("Sleep timer • \(sleepRemaining(end)) left")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(colors.primary)
                            .padding(.top, 6)
                    }
                } else {
                    Spacer()
                    MessageView(
                        icon: "music.note",
                        title: "Nothing playing",
                        message: "Pick a song from Home, Search or Library."
                    )
                    Spacer()
                }
            }
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $showQueue) {
            QueueSheet()
        }
        .sheet(item: $playlistPickerSong) { song in
            AddToPlaylistSheet(song: song)
        }
    }

    // MARK: Background

    private var backdrop: some View {
        ZStack {
            colors.background

            if settings.playerStyle == .nest, let url = engine.currentSong?.artworkURL(maxDimension: 300) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                            .blur(radius: 55)
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .opacity(colors.isDark ? 0.5 : 0.18)
            }

            if settings.playerStyle == .appleMusic {
                LinearGradient(
                    colors: [
                        colors.primary.opacity(colors.isDark ? 0.42 : 0.24),
                        colors.background
                    ],
                    startPoint: .top,
                    endPoint: .center
                )
            }

            LinearGradient(
                colors: [Color.clear, colors.background.opacity(colors.isDark ? 0.92 : 0.86)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.88)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close player")

            VStack(alignment: .leading, spacing: 1) {
                Text(engine.queueTitle ?? "Now playing")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
                if engine.isLocked {
                    Text("Listen Together • host controls playback")
                        .font(.caption2)
                        .foregroundColor(colors.primary)
                }
            }

            Spacer(minLength: 4)

            if let song = engine.currentSong {
                Menu {
                    Button {
                        playlistPickerSong = song
                    } label: {
                        Label("Add to playlist", systemImage: "text.badge.plus")
                    }
                    downloadMenuButton(song)
                    Divider()
                    Button {
                        showLyrics.toggle()
                    } label: {
                        Label(showLyrics ? "Hide lyrics" : "Show lyrics", systemImage: "quote.bubble")
                    }
                    Button {
                        library.toggleLike(song)
                    } label: {
                        Label(library.isLiked(song) ? "Remove from Liked Songs" : "Add to Liked Songs", systemImage: library.isLiked(song) ? "heart.slash" : "heart")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline.weight(.semibold))
                        .foregroundColor(colors.onSurface)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.88)))
                }
                .accessibilityLabel("More options")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func downloadMenuButton(_ song: Song) -> some View {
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

    private var lockedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
            Text("You are a guest. The host controls playback for the room.")
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption.weight(.medium))
        .foregroundColor(colors.onPrimaryContainer)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(colors.primaryContainer)
        )
        .padding(.horizontal, 18)
        .padding(.bottom, 4)
    }

    // MARK: Artwork

    private var artworkSide: CGFloat {
        min(UIScreen.main.bounds.width - 56, 348)
    }

    private func artworkArea(_ song: Song) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            ArtworkView(
                url: song.thumbnail,
                cornerRadius: settings.playerStyle == .appleMusic ? 14 : 26,
                maxDimension: 900
            )
            .frame(width: artworkSide, height: artworkSide)
            .shadow(color: Color.black.opacity(colors.isDark ? 0.55 : 0.22), radius: 28, x: 0, y: 16)
            .scaleEffect(engine.isPlaying ? 1.0 : 0.94)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: engine.isPlaying)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 24)
    }

    // MARK: Info, progress, controls

    private func infoRow(_ song: Song) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(song.title)
                        .font(.title2.weight(.bold))
                        .foregroundColor(colors.onSurface)
                        .lineLimit(2)
                    if song.isExplicit {
                        Text("E")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(colors.secondary.opacity(0.25))
                            .foregroundColor(colors.onSurface)
                            .cornerRadius(3)
                    }
                }
                Text(song.subtitle)
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Button {
                library.toggleLike(song)
            } label: {
                Image(systemName: library.isLiked(song) ? "heart.fill" : "heart")
                    .font(.title3.weight(.semibold))
                    .foregroundColor(library.isLiked(song) ? colors.primary : colors.onSurface)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.88)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(library.isLiked(song) ? "Remove from Liked Songs" : "Like")

            Button {
                if downloads.isDownloaded(song) {
                    downloads.delete(song)
                } else if downloads.isDownloading(song) {
                    downloads.cancelDownload(song)
                } else {
                    downloads.download(song)
                }
            } label: {
                Group {
                    if let progress = downloads.downloadProgress(for: song) {
                        ProgressView(value: progress)
                            .progressViewStyle(.circular)
                            .tint(colors.primary)
                    } else {
                        Image(systemName: downloads.isDownloaded(song) ? "arrow.down.circle.fill" : "arrow.down.circle")
                            .font(.title3.weight(.semibold))
                            .foregroundColor(downloads.isDownloaded(song) ? colors.primary : colors.onSurface)
                    }
                }
                .frame(width: 42, height: 42)
                .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.88)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(downloads.isDownloaded(song) ? "Remove download" : "Download")
        }
        .padding(.horizontal, 22)
        .padding(.top, 4)
    }

    private var progressArea: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { dragValue ?? engine.currentTime },
                    set: { dragValue = $0 }
                ),
                in: 0...max(engine.duration, 1),
                onEditingChanged: { editing in
                    if !editing {
                        if let value = dragValue {
                            engine.seek(toSeconds: value)
                        }
                        dragValue = nil
                    }
                }
            )
            .tint(colors.primary)
            .disabled(engine.isLocked)

            HStack {
                Text(formatDuration(dragValue ?? engine.currentTime))
                Spacer()
                Text(formatDuration(engine.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundColor(colors.secondary)
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            Group {
                Spacer(minLength: 0)
                Button {
                    engine.toggleShuffle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(engine.isShuffled ? colors.primary : colors.onSurface)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(engine.isLocked)
                .accessibilityLabel("Shuffle")
            }

            Spacer(minLength: 0)
            Button {
                engine.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
                    .foregroundColor(colors.onSurface)
                    .frame(width: 54, height: 54)
            }
            .buttonStyle(.plain)
            .disabled(engine.isLocked || !engine.canGoPrevious)
            .opacity(engine.canGoPrevious && !engine.isLocked ? 1 : 0.4)
            .accessibilityLabel("Previous")

            Spacer(minLength: 0)
            Button {
                engine.togglePlayPause()
            } label: {
                ZStack {
                    Circle().fill(colors.primary)
                    if engine.isLoading {
                        ProgressView()
                            .tint(colors.onPrimary)
                    } else {
                        Image(systemName: engine.isLocked ? "lock.fill" : (engine.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(colors.onPrimary)
                    }
                }
                .frame(width: 76, height: 76)
                .shadow(color: colors.primary.opacity(0.35), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .disabled(engine.isLocked || engine.isLoading)
            .accessibilityLabel(engine.isPlaying ? "Pause" : "Play")

            Spacer(minLength: 0)
            Button {
                engine.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
                    .foregroundColor(colors.onSurface)
                    .frame(width: 54, height: 54)
            }
            .buttonStyle(.plain)
            .disabled(engine.isLocked || !engine.canGoNext)
            .opacity(engine.canGoNext && !engine.isLocked ? 1 : 0.4)
            .accessibilityLabel("Next")

            Spacer(minLength: 0)
            Button {
                engine.cycleRepeatMode()
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: engine.repeatMode.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(engine.repeatMode == .off ? colors.onSurface : colors.primary)
                    if engine.repeatMode == .all {
                        Circle()
                            .fill(colors.primary)
                            .frame(width: 6, height: 6)
                            .offset(x: 1, y: 1)
                    }
                }
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(engine.isLocked)
            .accessibilityLabel(engine.repeatMode.label)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            PlayerCircleButton(icon: "quote.bubble", isActive: showLyrics, size: 42) {
                showLyrics.toggle()
            }
            .accessibilityLabel("Lyrics")

            PlayerCircleButton(icon: "list.bullet", isActive: showQueue, size: 42) {
                showQueue = true
            }
            .accessibilityLabel("Queue")

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Image(systemName: "speaker.fill")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                Slider(value: $engine.volume, in: 0...1)
                    .tint(colors.primary)
                    .frame(width: 92)
                Image(systemName: "speaker.wave.3.fill")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
            }

            Spacer(minLength: 4)

            Menu {
                Button("Off") {
                    engine.setSleepTimer(minutes: nil)
                }
                ForEach([5, 15, 30, 45, 60], id: \.self) { minutes in
                    Button("\(minutes) minutes") {
                        engine.setSleepTimer(minutes: minutes)
                    }
                }
            } label: {
                Image(systemName: "bed.double.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(engine.sleepTimerEnd != nil ? colors.primary : colors.onSurface)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(colors.surfaceContainerHigh.opacity(0.88)))
            }
            .accessibilityLabel("Sleep timer")
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(colors.error)
            Text(error)
                .font(.footnote)
                .foregroundColor(colors.onSurface)
                .lineLimit(2)
            Spacer(minLength: 4)
            Button("Retry") {
                engine.retry()
            }
            .font(.footnote.weight(.semibold))
            .foregroundColor(colors.primary)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(colors.surfaceContainerHigh)
        )
        .padding(.horizontal, 22)
        .padding(.top, 6)
    }

    private func sleepRemaining(_ end: Date) -> String {
        let seconds = max(0, Int(end.timeIntervalSinceNow.rounded()))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

// MARK: - Queue

struct QueueSheet: View {
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if engine.queue.isEmpty {
                    MessageView(
                        icon: "list.bullet",
                        title: "Queue is empty",
                        message: "Play a song or add tracks from a menu."
                    )
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            HStack {
                                Text(engine.queueTitle ?? "Queue")
                                    .font(.headline)
                                    .foregroundColor(colors.onSurface)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(engine.queue.count) track\(engine.queue.count == 1 ? "" : "s")")
                                    .font(.caption)
                                    .foregroundColor(colors.secondary)
                            }
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.top, 8)
                            .padding(.bottom, 4)

                            ForEach(Array(engine.queue.indices), id: \.self) { index in
                                queueRow(index: index)
                            }
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(colors.background.ignoresSafeArea())
            .navigationTitle("Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func queueRow(index: Int) -> some View {
        if engine.queue.indices.contains(index) {
            let song = engine.queue[index]
            let isCurrent = index == engine.currentIndex
            Button {
                engine.jump(to: index)
            } label: {
                HStack(spacing: 12) {
                    if isCurrent {
                        Image(systemName: "waveform")
                            .font(.subheadline)
                            .foregroundColor(colors.primary)
                            .frame(width: 22)
                    } else {
                        Text("\(index + 1)")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(colors.secondary)
                            .frame(width: 22, alignment: .trailing)
                    }

                    ArtworkView(url: song.thumbnail, cornerRadius: 8, maxDimension: 200)
                        .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title)
                            .font(.subheadline.weight(isCurrent ? .bold : .medium))
                            .foregroundColor(isCurrent ? colors.primary : colors.onSurface)
                            .lineLimit(1)
                        Text(song.subtitle)
                            .font(.caption)
                            .foregroundColor(colors.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if let duration = song.durationText {
                        Text(duration)
                            .font(.caption.monospacedDigit())
                            .foregroundColor(colors.secondary)
                    }
                }
                .padding(.horizontal, NestMetrics.gutter)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(engine.isLocked && !isCurrent)
            .contextMenu {
                if !isCurrent {
                    Button(role: .destructive) {
                        engine.removeFromQueue(at: IndexSet(integer: index))
                    } label: {
                        Label("Remove from queue", systemImage: "trash")
                    }
                }
            }
        }
    }
}
