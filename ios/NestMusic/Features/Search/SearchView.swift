//
//  SearchView.swift
//  Nest Music
//
//  Search with live suggestions, recent searches and mixed YouTube Music
//  results (songs, artists, albums, playlists).
//

import SwiftUI

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query = ""
    @Published var results: [SearchItem] = []
    @Published var suggestions: [String] = []
    @Published var isSearching = false
    @Published var hasSearched = false
    @Published var errorMessage: String?

    private var suggestionTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var programmaticQuery: String?

    func queryDidChange(_ newValue: String) {
        if let programmaticQuery, programmaticQuery == newValue {
            self.programmaticQuery = nil
            return
        }
        programmaticQuery = nil
        suggestionTask?.cancel()
        let trimmed = newValue.trimmed

        if trimmed.isEmpty {
            suggestions = []
            if hasSearched {
                hasSearched = false
                results = []
                errorMessage = nil
                isSearching = false
                searchTask?.cancel()
            }
            return
        }

        if hasSearched {
            hasSearched = false
            results = []
            errorMessage = nil
            isSearching = false
            searchTask?.cancel()
        }

        suggestionTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 250_000_000)
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            let values = (try? await InnerTubeClient.shared.searchSuggestions(query: trimmed)) ?? []
            guard !Task.isCancelled else { return }
            if self.query.trimmed == trimmed {
                self.suggestions = values
            }
        }
    }

    func submit(_ raw: String) {
        let q = raw.trimmed
        guard !q.isEmpty else { return }
        suggestionTask?.cancel()
        searchTask?.cancel()
        suggestions = []
        hasSearched = true
        isSearching = true
        errorMessage = nil
        results = []
        if query != q {
            programmaticQuery = q
            query = q
        }
        LibraryStore.shared.addRecentSearch(q)

        searchTask = Task { [weak self] in
            do {
                let items = try await InnerTubeClient.shared.search(query: q)
                guard !Task.isCancelled, let self else { return }
                if self.query.trimmed == q {
                    self.results = items
                    self.isSearching = false
                }
            } catch {
                guard !Task.isCancelled, let self else { return }
                if self.query.trimmed == q {
                    self.errorMessage = error.localizedDescription
                    self.isSearching = false
                }
            }
        }
    }
}

struct SearchView: View {
    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.nestColors) private var colors
    @StateObject private var vm = SearchViewModel()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if vm.query.trimmed.isEmpty {
                    idleContent
                } else if !vm.hasSearched {
                    suggestionContent
                } else if vm.isSearching {
                    LoadingView(label: "Searching…")
                        .padding(.top, 36)
                } else if let error = vm.errorMessage {
                    MessageView(
                        icon: "exclamationmark.triangle",
                        title: "Search failed",
                        message: error,
                        retryTitle: "Try again"
                    ) {
                        vm.submit(vm.query)
                    }
                    .padding(.top, 20)
                } else if vm.results.isEmpty {
                    MessageView(
                        icon: "magnifyingglass",
                        title: "No results",
                        message: "Try a different spelling or a broader query."
                    )
                    .padding(.top, 20)
                } else {
                    ForEach(vm.results) { item in
                        resultRow(item)
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 6)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $vm.query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Songs, albums, artists…"
        )
        .onSubmit(of: .search) {
            vm.submit(vm.query)
        }
        .onChange(of: vm.query) { newValue in
            vm.queryDidChange(newValue)
        }
    }

    private var idleContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if library.recentSearches.isEmpty {
                MessageView(
                    icon: "magnifyingglass",
                    title: "Find your music",
                    message: "Search YouTube Music for songs, albums, artists and playlists."
                )
                .padding(.top, 28)
            } else {
                HStack {
                    Text("Recent searches")
                        .font(.headline)
                        .foregroundColor(colors.onSurface)
                    Spacer()
                    Button("Clear") {
                        library.clearRecentSearches()
                    }
                    .font(.subheadline)
                    .foregroundColor(colors.primary)
                }
                .padding(.horizontal, NestMetrics.gutter)

                VStack(spacing: 0) {
                    ForEach(library.recentSearches, id: \.self) { term in
                        Button {
                            vm.submit(term)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .foregroundColor(colors.secondary)
                                Text(term)
                                    .foregroundColor(colors.onSurface)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.caption)
                                    .foregroundColor(colors.secondary)
                            }
                            .padding(.horizontal, NestMetrics.gutter)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var suggestionContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            if vm.suggestions.isEmpty {
                Text("Press Return to search for “\(vm.query.trimmed)”.")
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .padding(.horizontal, NestMetrics.gutter)
                    .padding(.top, 20)
            } else {
                ForEach(vm.suggestions, id: \.self) { suggestion in
                    Button {
                        vm.submit(suggestion)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(colors.secondary)
                            Text(suggestion)
                                .foregroundColor(colors.onSurface)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "arrow.up.left")
                                .font(.caption)
                                .foregroundColor(colors.secondary)
                        }
                        .padding(.horizontal, NestMetrics.gutter)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func resultRow(_ item: SearchItem) -> some View {
        switch item {
        case .song(let song):
            Button {
                engine.play(song)
            } label: {
                SongRow(song: song, isActive: engine.currentSong?.videoId == song.videoId)
            }
            .buttonStyle(.plain)
            .songActions(song)
        case .artist(let artist):
            NavigationLink(value: AppRoute.artist(artist.browseId)) {
                CollectionRow(title: artist.name, subtitle: "Artist", thumbnail: artist.thumbnail, isCircle: true)
            }
            .buttonStyle(.plain)
        case .album(let album):
            NavigationLink(value: AppRoute.album(album.browseId)) {
                CollectionRow(title: album.title, subtitle: album.artist ?? "Album", thumbnail: album.thumbnail)
            }
            .buttonStyle(.plain)
        case .playlist(let playlist):
            NavigationLink(value: AppRoute.playlist(browseId: playlist.browseId, title: playlist.title, thumbnail: playlist.thumbnail)) {
                CollectionRow(
                    title: playlist.title,
                    subtitle: playlist.author ?? playlist.subtitle ?? "Playlist",
                    thumbnail: playlist.thumbnail,
                    placeholderIcon: "music.note.list"
                )
            }
            .buttonStyle(.plain)
        }
    }
}
