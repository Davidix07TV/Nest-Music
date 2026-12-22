//
//  LyricsView.swift
//  Nest Music
//
//  Synced (LRC) and plain lyrics pane for the full player.
//

import SwiftUI

struct LyricsPane: View {
    @ObservedObject var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Label("Lyrics", systemImage: "quote.bubble")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                Spacer()
                if let lyrics = engine.lyrics {
                    Text(lyrics.provider + (lyrics.isSynced ? " • synced" : ""))
                        .font(.caption2)
                        .foregroundColor(colors.secondary)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 6)

            if engine.isLoadingLyrics {
                LoadingView(label: "Looking for lyrics…")
                    .frame(maxHeight: .infinity)
            } else if let lyrics = engine.lyrics {
                if lyrics.isSynced {
                    syncedList(lyrics)
                } else {
                    plainList(lyrics)
                }
            } else {
                MessageView(
                    icon: "text.quote",
                    title: "No lyrics found",
                    message: "LRCLIB has no lyrics for this track yet."
                )
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func activeLineId(_ lyrics: Lyrics) -> Int? {
        let time = engine.currentTime
        return lyrics.lines.last(where: { ($0.time ?? 0) <= time })?.id
    }

    private func syncedList(_ lyrics: Lyrics) -> some View {
        let activeId = activeLineId(lyrics)
        return ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(lyrics.lines) { line in
                        Text(line.text)
                            .font(.title3.weight(line.id == activeId ? .bold : .medium))
                            .foregroundColor(line.id == activeId ? colors.onSurface : colors.secondary.opacity(0.72))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.id)
                    }
                }
                .padding(.vertical, 24)
                .padding(.horizontal, 4)
            }
            .onChange(of: activeId) { newId in
                guard let newId else { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(newId, anchor: .center)
                }
            }
            .onAppear {
                if let activeId {
                    proxy.scrollTo(activeId, anchor: .center)
                }
            }
        }
    }

    private func plainList(_ lyrics: Lyrics) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(lyrics.lines) { line in
                    Text(line.text)
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundColor(colors.onSurface.opacity(0.86))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 20)
            .padding(.horizontal, 4)
        }
    }
}
