//
//  DownloadsView.swift
//  Nest Music
//
//  Offline downloads: in-progress list, saved tracks and storage cleanup.
//

import SwiftUI

struct DownloadsView: View {
    @Environment(\.nestColors) private var colors

    var body: some View {
        ScrollView {
            DownloadsListView()
                .padding(.top, 8)
                .padding(.bottom, 28)
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Downloads")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DownloadsListView: View {
    @EnvironmentObject private var downloads: DownloadStore
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors
    @State private var confirmDeleteAll = false

    private var songs: [Song] { downloads.downloadedSongs }
    private var activeIds: [String] { downloads.progress.keys.sorted() }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(downloads.downloads.count) downloaded")
                        .font(.headline)
                        .foregroundColor(colors.onSurface)
                    Text(downloads.formattedSize)
                        .font(.subheadline)
                        .foregroundColor(colors.secondary)
                }
                Spacer()
                if !downloads.downloads.isEmpty {
                    Button {
                        confirmDeleteAll = true
                    } label: {
                        Label("Delete all", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(colors.error)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, NestMetrics.gutter)

            if !activeIds.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Downloading")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.onSurface)
                    ForEach(activeIds, id: \.self) { id in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(id)
                                    .font(.caption)
                                    .foregroundColor(colors.secondary)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Int(((downloads.progress[id] ?? 0) * 100).rounded()))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(colors.secondary)
                            }
                            ProgressView(value: downloads.progress[id] ?? 0)
                                .tint(colors.primary)
                        }
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(colors.surfaceContainer)
                )
                .padding(.horizontal, NestMetrics.gutter)
            }

            if songs.isEmpty && activeIds.isEmpty {
                MessageView(
                    icon: "arrow.down.circle",
                    title: "No downloads yet",
                    message: "Open a song menu or the player menu and choose Download to listen offline."
                )
                .padding(.top, 16)
            } else if !songs.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                        Button {
                            engine.play(songs: songs, startingAt: index, title: "Downloads")
                        } label: {
                            SongRow(
                                song: song,
                                isActive: engine.currentSong?.videoId == song.videoId,
                                showIndex: index + 1
                            )
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .songActions(song)

                        if index < songs.count - 1 {
                            Divider()
                                .padding(.leading, 86)
                        }
                    }
                }
            }
        }
        .confirmationDialog("Delete all downloads?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) {
                downloads.deleteAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Offline audio files are removed from this device.")
        }
    }
}
