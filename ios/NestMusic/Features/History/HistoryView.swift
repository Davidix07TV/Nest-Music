//
//  HistoryStatsView.swift
//  Nest Music
//
//  Listening history and annual-style stats computed from the local store.
//

import Foundation
import SwiftUI

// MARK: - History

struct HistoryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors
    @State private var showClearConfirm = false

    var body: some View {
        Group {
            if library.history.isEmpty {
                MessageView(
                    icon: "clock.arrow.circlepath",
                    title: "No history yet",
                    message: "Songs you play will appear here."
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(library.history) { entry in
                            Button {
                                engine.play(entry.song)
                            } label: {
                                SongRow(
                                    song: entry.song,
                                    isActive: engine.currentSong?.videoId == entry.song.videoId,
                                    trailingText: "\(entry.song.subtitle) • \(entry.playedAt.formatted(date: .abbreviated, time: .shortened))"
                                )
                                .padding(.horizontal, NestMetrics.gutter)
                                .padding(.vertical, 7)
                            }
                            .buttonStyle(.plain)
                            .songActions(entry.song)

                            Divider()
                                .padding(.leading, 80)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if !library.history.isEmpty {
                    Button("Clear") {
                        showClearConfirm = true
                    }
                }
            }
        }
        .alert("Clear history?", isPresented: $showClearConfirm) {
            Button("Clear", role: .destructive) {
                library.clearHistory()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your listening history is removed. Stats are kept.")
        }
    }
}

// MARK: - Stats

struct StatsView: View {
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @State private var showClearConfirm = false

    private var topSongs: [SongStat] { ListeningStats.topSongs(library.stats) }
    private var topAlbums: [AlbumListeningStat] { ListeningStats.topAlbums(library.stats) }
    private var topArtists: [ArtistListeningStat] { ListeningStats.topArtists(library.stats) }

    var body: some View {
        ScrollView {
            if library.stats.isEmpty {
                MessageView(
                    icon: "chart.bar.fill",
                    title: "No listening stats yet",
                    message: "Play some music and your minutes, top songs, albums and artists will show up here."
                )
                .padding(.top, 50)
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    summaryGrid

                    if !topSongs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionTitle("Top songs")
                            ForEach(Array(topSongs.prefix(10).enumerated()), id: \.offset) { index, stat in
                                topSongRow(rank: index + 1, stat: stat)
                            }
                        }
                    }

                    if !topAlbums.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionTitle("Top albums")
                            ForEach(Array(topAlbums.prefix(5).enumerated()), id: \.offset) { index, album in
                                statRow(
                                    rank: index + 1,
                                    title: album.name,
                                    subtitle: album.artist ?? "Album",
                                    detail: ListeningStats.format(seconds: album.seconds),
                                    thumbnail: album.thumbnail,
                                    isCircle: false,
                                    icon: "square.stack"
                                )
                            }
                        }
                    }

                    if !topArtists.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionTitle("Top artists")
                            ForEach(Array(topArtists.prefix(5).enumerated()), id: \.offset) { index, artist in
                                statRow(
                                    rank: index + 1,
                                    title: artist.name,
                                    subtitle: "Artist",
                                    detail: ListeningStats.format(seconds: artist.seconds),
                                    thumbnail: artist.thumbnail,
                                    isCircle: true,
                                    icon: "person.fill"
                                )
                            }
                        }
                    }

                    Button {
                        showClearConfirm = true
                    } label: {
                        Label("Clear listening data", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(colors.error)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(colors.surfaceContainer)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, NestMetrics.gutter)
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Stats")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Clear listening data?", isPresented: $showClearConfirm) {
            Button("Clear", role: .destructive) {
                library.clearListeningData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("History and stats are removed from this device. Likes, playlists and downloads are kept.")
        }
    }

    private var summaryGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            spacing: 12
        ) {
            statCard(
                title: "Minutes listened",
                value: "\(Int((ListeningStats.totalSeconds(library.stats) / 60.0).rounded()))",
                icon: "clock.fill"
            )
            statCard(
                title: "Total plays",
                value: "\(ListeningStats.totalPlays(library.stats))",
                icon: "play.circle.fill"
            )
            statCard(
                title: "Unique songs",
                value: "\(library.stats.count)",
                icon: "music.note"
            )
            statCard(
                title: "Unique artists",
                value: "\(topArtists.count)",
                icon: "person.2.fill"
            )
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func statCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(colors.primary)
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(colors.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundColor(colors.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.surfaceContainer)
        )
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundColor(colors.onSurface)
            .padding(.horizontal, NestMetrics.gutter)
    }

    private func topSongRow(rank: Int, stat: SongStat) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundColor(rank <= 3 ? colors.primary : colors.secondary)
                .frame(width: 24, alignment: .trailing)

            ArtworkView(url: stat.song.thumbnail, cornerRadius: 8, maxDimension: 200)
                .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text(stat.song.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                Text("\(stat.playCount) play\(stat.playCount == 1 ? "" : "s") • \(ListeningStats.format(seconds: stat.secondsListened))")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, NestMetrics.gutter)
        .padding(.vertical, 6)
    }

    private func statRow(
        rank: Int,
        title: String,
        subtitle: String,
        detail: String,
        thumbnail: String?,
        isCircle: Bool,
        icon: String
    ) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundColor(rank <= 3 ? colors.primary : colors.secondary)
                .frame(width: 24, alignment: .trailing)

            ArtworkView(
                url: thumbnail,
                cornerRadius: isCircle ? 23 : 8,
                maxDimension: 200,
                placeholderIcon: isCircle ? "person.fill" : icon
            )
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(detail)
                .font(.caption.monospacedDigit())
                .foregroundColor(colors.secondary)
        }
        .padding(.horizontal, NestMetrics.gutter)
        .padding(.vertical, 6)
    }
}
