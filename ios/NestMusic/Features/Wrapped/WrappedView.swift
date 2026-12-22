//
//  WrappedView.swift
//  Nest Music
//
//  Nest Music Wrapped: 14 black-poster pages (welcome, minutes, totals, #1
//  reveals, top 5 songs/albums/artists, recap playlist, conclusion).
//

import Foundation
import SwiftUI

enum WrappedPage: Int, CaseIterable {
    case welcome
    case minutesTease
    case minutesReveal
    case totalSongs
    case topSongReveal
    case top5Songs
    case totalAlbums
    case topAlbumReveal
    case top5Albums
    case totalArtists
    case topArtistReveal
    case top5Artists
    case playlist
    case conclusion
}

struct WrappedData {
    let year: Int
    let totalMinutes: Int
    let totalPlays: Int
    let uniqueSongs: Int
    let topSongs: [SongStat]
    let topAlbums: [AlbumListeningStat]
    let topArtists: [ArtistListeningStat]

    init(year: Int, stats: [String: SongStat]) {
        self.year = year
        self.totalMinutes = ListeningStats.totalMinutes(stats)
        self.totalPlays = ListeningStats.totalPlays(stats)
        self.uniqueSongs = stats.count
        self.topSongs = ListeningStats.topSongs(stats)
        self.topAlbums = ListeningStats.topAlbums(stats)
        self.topArtists = ListeningStats.topArtists(stats)
    }

    var hasData: Bool { uniqueSongs > 0 }

    var playlistSongs: [Song] {
        Array(topSongs.prefix(50).map(\.song))
    }
}

private enum WrappedStyle {
    static let accent = Color(hex: 0xFA2D48)
    static let ink = Color.white
    static let inkMuted = Color.white.opacity(0.62)
    static let inkFaint = Color.white.opacity(0.3)
    static let surface = Color(hex: 0x141416)
    static let surfaceRaised = Color(hex: 0x1E1E21)
    static let onInk = Color(hex: 0x0A0A0B)
    static let pageCount = WrappedPage.allCases.count
}

struct WrappedView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var page: Int = WrappedPage.welcome.rawValue
    @State private var playlistSaved = false

    private var year: Int { AppSettings.wrappedYear() }
    private var data: WrappedData { WrappedData(year: year, stats: library.stats) }
    private var playlistName: String { "Nest Music \(year)" }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $page) {
                ForEach(WrappedPage.allCases, id: \.rawValue) { item in
                    pageView(item).tag(item.rawValue)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background(Color.black.ignoresSafeArea())
        }
        .overlay(alignment: .top) {
            topChrome
        }
        .overlay(alignment: .bottomTrailing) {
            if page < WrappedPage.conclusion.rawValue {
                nextButton
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            settings.markWrappedSeen()
            playlistSaved = library.playlists.contains { $0.name == playlistName }
        }
    }

    @ViewBuilder
    private func pageView(_ item: WrappedPage) -> some View {
        switch item {
        case .welcome: welcomePage
        case .minutesTease: minutesTeasePage
        case .minutesReveal: minutesRevealPage
        case .totalSongs: totalSongsPage
        case .topSongReveal: topSongPage
        case .top5Songs: top5SongsPage
        case .totalAlbums: totalAlbumsPage
        case .topAlbumReveal: topAlbumPage
        case .top5Albums: top5AlbumsPage
        case .totalArtists: totalArtistsPage
        case .topArtistReveal: topArtistPage
        case .top5Artists: top5ArtistsPage
        case .playlist: playlistPage
        case .conclusion: conclusionPage
        }
    }

    // MARK: - Chrome

    private var topChrome: some View {
        VStack(spacing: 10) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundColor(WrappedStyle.ink)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Wrapped")

                Spacer()

                Text("\(page + 1) / \(WrappedStyle.pageCount)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundColor(WrappedStyle.inkMuted)

                Spacer()

                Color.clear
                    .frame(width: 34, height: 34)
            }
            .padding(.horizontal, 20)

            HStack(spacing: 4) {
                ForEach(0..<WrappedStyle.pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index <= page ? WrappedStyle.ink : Color.white.opacity(0.2))
                        .frame(height: 3)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 8)
    }

    private var nextButton: some View {
        Button {
            if page < WrappedStyle.pageCount - 1 {
                page += 1
            }
        } label: {
            Image(systemName: "chevron.right")
                .font(.headline.weight(.bold))
                .foregroundColor(WrappedStyle.onInk)
                .frame(width: 48, height: 48)
                .background(Circle().fill(WrappedStyle.ink))
                .shadow(color: WrappedStyle.accent.opacity(0.45), radius: 16, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 22)
        .padding(.bottom, 24)
        .accessibilityLabel("Next page")
    }

    // MARK: - Building blocks

    private func pageShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 30)
            content()
            Spacer(minLength: 30)
        }
        .padding(.horizontal, 28)
        .padding(.top, 56)
        .padding(.bottom, 72)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .tracking(2.4)
            .foregroundColor(WrappedStyle.inkMuted)
            .multilineTextAlignment(.center)
    }

    private func bigTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 29, weight: .bold, design: .rounded))
            .foregroundColor(WrappedStyle.ink)
            .multilineTextAlignment(.center)
            .lineLimit(4)
            .minimumScaleFactor(0.7)
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16, weight: .regular))
            .foregroundColor(WrappedStyle.inkMuted)
            .multilineTextAlignment(.center)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(WrappedStyle.inkFaint)
            .multilineTextAlignment(.center)
    }

    private func hairline() -> some View {
        Rectangle()
            .fill(Color.white.opacity(0.18))
            .frame(width: 96, height: 1)
            .padding(.vertical, 2)
    }

    private func bigNumber(_ value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 88, weight: .heavy, design: .rounded))
                .foregroundColor(WrappedStyle.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
            Text(unit.uppercased())
                .font(.subheadline.weight(.bold))
                .tracking(3)
                .foregroundColor(WrappedStyle.accent)
        }
        .frame(maxWidth: .infinity)
    }

    private func cover(_ url: String?, size: CGFloat, circle: Bool = false, icon: String = "music.note") -> some View {
        ArtworkView(
            url: url,
            cornerRadius: circle ? size / 2 : 22,
            maxDimension: 800,
            placeholderIcon: circle ? "person.fill" : icon
        )
        .frame(width: size, height: size)
        .shadow(color: WrappedStyle.accent.opacity(0.38), radius: 34, x: 0, y: 16)
    }

    private func primaryButton(
        _ title: String,
        icon: String? = nil,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.bold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundColor(enabled ? WrappedStyle.onInk : WrappedStyle.inkMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                Capsule().fill(enabled ? WrappedStyle.ink : WrappedStyle.surfaceRaised)
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func minutesText(_ seconds: Double) -> String {
        ListeningStats.format(seconds: seconds, alwaysMinutes: true)
    }

    private func minutesSubtitle(_ seconds: Double) -> String {
        let minutes = Int((max(0, seconds) / 60.0).rounded())
        return "\(minutes) minute\(minutes == 1 ? "" : "s")"
    }

    private func rankRow(
        rank: Int,
        title: String,
        subtitle: String,
        thumbnail: String?,
        circle: Bool = false,
        icon: String = "music.note"
    ) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(rank == 1 ? WrappedStyle.accent : WrappedStyle.inkMuted)
                .frame(width: 28, alignment: .trailing)

            ArtworkView(
                url: thumbnail,
                cornerRadius: circle ? 22 : 8,
                maxDimension: 200,
                placeholderIcon: circle ? "person.fill" : icon
            )
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(WrappedStyle.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(WrappedStyle.inkMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
    }

    // MARK: - Pages 0-2: welcome + minutes

    private var welcomePage: some View {
        pageShell {
            Text(String(year))
                .font(.system(size: 104, weight: .heavy, design: .rounded))
                .foregroundColor(WrappedStyle.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            hairline()
            eyebrow("Nest Music Wrapped")
            bodyText(data.hasData
                     ? "A year of music, measured in minutes, repeats and the songs you kept coming back to."
                     : "Your year in music starts here. Play a few songs and come back to fill it with numbers.")
                .padding(.horizontal, 8)
            primaryButton("Start", icon: "play.fill") {
                page = WrappedPage.minutesTease.rawValue
            }
            .padding(.top, 18)
            hint("Swipe or tap the arrow to move through your year.")
                .padding(.top, 12)
        }
    }

    private var minutesTeasePage: some View {
        pageShell {
            eyebrow("Minutes listened")
            bigTitle(data.hasData
                     ? "You pressed play. A lot."
                     : "Your headphones are waiting.")
                .padding(.top, 26)
            hairline()
                .padding(.vertical, 12)
            bodyText(data.hasData
                     ? "Every commute, study session and late night added up. Ready to see how much time you gave to music?"
                     : "Once you start listening, every minute counts. Come back after a few songs to see your recap.")
                .padding(.horizontal, 8)
            primaryButton("Reveal my minutes", icon: "clock.fill") {
                page = WrappedPage.minutesReveal.rawValue
            }
            .padding(.top, 26)
            hint("Swipe to continue.")
                .padding(.top, 12)
        }
    }

    private var minutesRevealPage: some View {
        pageShell {
            eyebrow("Minutes listened")
            bigNumber(minutesText(ListeningStats.totalSeconds(library.stats)), unit: "minutes")
                .padding(.top, 18)
            hairline()
                .padding(.vertical, 12)
            revealMinutesCopy
                .padding(.horizontal, 4)
        }
    }

    private var revealMinutesCopy: some View {
        let minutes = data.totalMinutes
        let hours = Double(minutes) / 60.0
        let prefix = Text("You spent ").foregroundColor(WrappedStyle.inkMuted)
        let highlight = Text("\(minutes) minutes").bold().foregroundColor(WrappedStyle.ink)
        let suffix = Text(" listening to music in \(String(year)). That is about \(String(format: "%.1f", hours)) hours of sound.")
            .foregroundColor(WrappedStyle.inkMuted)
        return (prefix + highlight + suffix)
            .font(.system(size: 16))
            .multilineTextAlignment(.center)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Pages 3-5: songs

    private var totalSongsPage: some View {
        pageShell {
            eyebrow("You played")
            bigNumber("\(data.uniqueSongs)", unit: data.uniqueSongs == 1 ? "song" : "songs")
                .padding(.top, 18)
            hairline()
                .padding(.vertical, 12)
            bodyText(data.uniqueSongs == 0
                     ? "No songs counted yet. Press play and your year starts filling in."
                     : "Different tracks in your \(String(year)) rotation.")
        }
    }

    private var topSongPage: some View {
        pageShell {
            eyebrow("Your #1 song")
            if let top = data.topSongs.first {
                cover(top.song.thumbnail, size: 208)
                    .padding(.top, 22)
                    .padding(.bottom, 22)
                bigTitle(top.song.title)
                hairline()
                    .padding(.vertical, 12)
                bodyText("You spent \(minutesSubtitle(top.secondsListened)) with this song.")
            } else {
                bigTitle("No top song yet")
                    .padding(.top, 30)
                hairline()
                    .padding(.vertical, 12)
                bodyText("Play a few tracks and your number one will show up here.")
            }
        }
    }

    private var top5SongsPage: some View {
        pageShell {
            eyebrow("Top 5 songs")
            if data.topSongs.isEmpty {
                bodyText("Not enough plays yet. Your top five songs will appear here.")
                    .padding(.top, 28)
                hint("Keep listening.")
                    .padding(.top, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(data.topSongs.prefix(5).enumerated()), id: \.offset) { index, stat in
                        if index == 0 { hairline() }
                        rankRow(
                            rank: index + 1,
                            title: stat.song.title,
                            subtitle: stat.song.subtitle,
                            thumbnail: stat.song.thumbnail
                        )
                        hairline()
                    }
                }
                .padding(.top, 16)
                hint("The tracks that defined your year.")
                    .padding(.top, 14)
            }
        }
    }

    // MARK: - Pages 6-8: albums

    private var totalAlbumsPage: some View {
        pageShell {
            eyebrow("You visited")
            bigNumber("\(data.topAlbums.count)", unit: data.topAlbums.count == 1 ? "album" : "albums")
                .padding(.top, 18)
            hairline()
                .padding(.vertical, 12)
            bodyText(data.topAlbums.isEmpty
                     ? "Albums you play will be counted here."
                     : "Albums you kept coming back to this year.")
        }
    }

    private var topAlbumPage: some View {
        pageShell {
            eyebrow("Your #1 album")
            if let top = data.topAlbums.first {
                cover(top.thumbnail, size: 200, icon: "square.stack")
                    .padding(.top, 22)
                    .padding(.bottom, 22)
                bigTitle(top.name)
                hairline()
                    .padding(.vertical, 12)
                bodyText("\(top.artist ?? "Album") • \(minutesSubtitle(top.seconds))")
            } else {
                bigTitle("No top album yet")
                    .padding(.top, 30)
                hairline()
                    .padding(.vertical, 12)
                bodyText("Songs with album information will build your top album page.")
            }
        }
    }

    private var top5AlbumsPage: some View {
        pageShell {
            eyebrow("Top 5 albums")
            if data.topAlbums.isEmpty {
                bodyText("Not enough album plays yet. Your top five albums will appear here.")
                    .padding(.top, 28)
                hint("Keep listening.")
                    .padding(.top, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(data.topAlbums.prefix(5).enumerated()), id: \.offset) { index, album in
                        if index == 0 { hairline() }
                        rankRow(
                            rank: index + 1,
                            title: album.name,
                            subtitle: "\(minutesSubtitle(album.seconds)) • \(album.artist ?? "Album")",
                            thumbnail: album.thumbnail,
                            icon: "square.stack"
                        )
                        hairline()
                    }
                }
                .padding(.top, 16)
                hint("The records that stayed on repeat.")
                    .padding(.top, 14)
            }
        }
    }

    // MARK: - Pages 9-11: artists

    private var totalArtistsPage: some View {
        pageShell {
            eyebrow("You followed")
            bigNumber("\(data.topArtists.count)", unit: data.topArtists.count == 1 ? "artist" : "artists")
                .padding(.top, 18)
            hairline()
                .padding(.vertical, 12)
            bodyText(data.topArtists.isEmpty
                     ? "Artists you play will be counted here."
                     : "Artists who kept you company this year.")
        }
    }

    private var topArtistPage: some View {
        pageShell {
            eyebrow("Your #1 artist")
            if let top = data.topArtists.first {
                cover(top.thumbnail, size: 200, circle: true)
                    .padding(.top, 22)
                    .padding(.bottom, 22)
                bigTitle(top.name)
                hairline()
                    .padding(.vertical, 12)
                bodyText("You spent \(minutesSubtitle(top.seconds)) together.")
            } else {
                bigTitle("No top artist yet")
                    .padding(.top, 30)
                hairline()
                    .padding(.vertical, 12)
                bodyText("Play a few artists and your number one will appear here.")
            }
        }
    }

    private var top5ArtistsPage: some View {
        pageShell {
            eyebrow("Top 5 artists")
            if data.topArtists.isEmpty {
                bodyText("Not enough plays yet. Your top five artists will appear here.")
                    .padding(.top, 28)
                hint("Keep listening.")
                    .padding(.top, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(data.topArtists.prefix(5).enumerated()), id: \.offset) { index, artist in
                        if index == 0 { hairline() }
                        rankRow(
                            rank: index + 1,
                            title: artist.name,
                            subtitle: minutesSubtitle(artist.seconds),
                            thumbnail: artist.thumbnail,
                            circle: true
                        )
                        hairline()
                    }
                }
                .padding(.top, 16)
                hint("The voices of your year.")
                    .padding(.top, 14)
            }
        }
    }

    // MARK: - Page 12: playlist

    private var playlistPage: some View {
        pageShell {
            eyebrow("Your year in a playlist")
            playlistMosaic
                .padding(.top, 18)
                .padding(.bottom, 20)
            bigTitle(playlistName)
            bodyText(data.playlistSongs.isEmpty
                     ? "Play some songs first, then save them all in one playlist."
                     : "\(data.playlistSongs.count) song\(data.playlistSongs.count == 1 ? "" : "s") that soundtracked your \(String(year)).")
                .padding(.top, 10)
                .padding(.horizontal, 6)
            primaryButton(
                playlistSaved ? "Saved to your library" : "Create playlist",
                icon: playlistSaved ? "checkmark" : "plus",
                enabled: !playlistSaved
            ) {
                createPlaylist()
            }
            .padding(.top, 24)
            hint("You can find it in Library → Playlists.")
                .padding(.top, 12)
        }
    }

    private var playlistMosaic: some View {
        let songs = data.playlistSongs
        return ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(WrappedStyle.surface)
            if songs.isEmpty {
                ArtworkView(url: nil, cornerRadius: 20, placeholderIcon: "music.note.list")
                    .frame(width: 168, height: 168)
            } else {
                LazyVGrid(
                    columns: [GridItem(.fixed(84), spacing: 8), GridItem(.fixed(84), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(0..<4, id: \.self) { index in
                        let thumbnail: String? = index < songs.count ? songs[index].thumbnail : nil
                        ArtworkView(url: thumbnail, cornerRadius: 14, maxDimension: 300)
                            .frame(width: 84, height: 84)
                    }
                }
            }
        }
        .frame(width: 208, height: 208)
        .shadow(color: WrappedStyle.accent.opacity(0.35), radius: 30, x: 0, y: 14)
    }

    // MARK: - Page 13: conclusion

    private var shareText: String {
        let topSong = data.topSongs.first?.song.title ?? "no top song yet"
        return "My \(String(year)) in Nest Music: \(data.totalMinutes) minutes, \(data.uniqueSongs) songs and \(data.topArtists.count) artists. Top song: \(topSong)."
    }

    private var conclusionPage: some View {
        pageShell {
            eyebrow("The end")
            Text(String(year))
                .font(.system(size: 76, weight: .heavy, design: .rounded))
                .foregroundColor(WrappedStyle.ink)
                .padding(.top, 14)
            bigTitle("That was \(String(year)) in music.")
                .padding(.top, 8)
            hairline()
                .padding(.vertical, 14)
            bodyText("\(data.totalMinutes) minutes • \(data.uniqueSongs) songs • \(data.topArtists.count) artists")
            if playlistSaved {
                hint("“\(playlistName)” is saved in your Library.")
                    .padding(.top, 10)
            }
            ShareLink(item: shareText) {
                Label("Share your year", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(WrappedStyle.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(WrappedStyle.surfaceRaised))
            }
            .buttonStyle(.plain)
            .padding(.top, 22)

            primaryButton("Close") {
                dismiss()
            }
            .padding(.top, 10)
            hint("See you in \(String(year + 1)).")
                .padding(.top, 12)
        }
    }

    // MARK: - Actions

    private func createPlaylist() {
        guard !playlistSaved else { return }
        let playlist: LocalPlaylist
        if let existing = library.playlists.first(where: { $0.name == playlistName }) {
            playlist = existing
        } else {
            playlist = library.createPlaylist(name: playlistName)
        }
        for song in data.playlistSongs {
            library.add(song, toPlaylist: playlist.id)
        }
        playlistSaved = true
    }
}
