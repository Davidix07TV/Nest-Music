//
//  RootView.swift
//  Nest Music
//
//  Four-tab root (Home, Search, Listen Together, Library) with a floating mini
//  player on every tab and a full-screen Now Playing cover.
//

import SwiftUI

enum MainTab: String, CaseIterable {
    case home
    case search
    case together
    case library

    var title: String {
        switch self {
        case .home: return "Home"
        case .search: return "Search"
        case .together: return "Together"
        case .library: return "Library"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .together: return "person.2.fill"
        case .library: return "books.vertical.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors
    @State private var selectedTab: MainTab = .home
    @State private var showNowPlaying = false

    var body: some View {
        TabView(selection: $selectedTab) {
            tabStack(
                HomeView(
                    onOpenPlayer: { showNowPlaying = true },
                    onOpenSearch: { selectedTab = .search }
                )
            )
            .tabItem { Label(MainTab.home.title, systemImage: MainTab.home.icon) }
            .tag(MainTab.home)

            tabStack(SearchView())
                .tabItem { Label(MainTab.search.title, systemImage: MainTab.search.icon) }
                .tag(MainTab.search)

            tabStack(ListenTogetherView())
                .tabItem { Label(MainTab.together.title, systemImage: MainTab.together.icon) }
                .tag(MainTab.together)

            tabStack(LibraryView())
                .tabItem { Label(MainTab.library.title, systemImage: MainTab.library.icon) }
                .tag(MainTab.library)
        }
        .tint(colors.primary)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView()
        }
    }

    private func tabStack<Content: View>(_ content: Content) -> some View {
        NavigationStack {
            content.nestRoutes()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if engine.currentSong != nil {
                MiniPlayerView(onExpand: { showNowPlaying = true })
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            }
        }
    }
}

extension View {
    func nestRoutes() -> some View {
        navigationDestination(for: AppRoute.self) { route in
            AppRouteView(route: route)
        }
    }
}

struct AppRouteView: View {
    let route: AppRoute

    @ViewBuilder
    var body: some View {
        switch route {
        case .album(let browseId):
            AlbumDetailView(browseId: browseId)
        case .artist(let browseId):
            ArtistDetailView(browseId: browseId)
        case .playlist(let browseId, let title, let thumbnail):
            PlaylistDetailView(browseId: browseId, initialTitle: title, initialThumbnail: thumbnail)
        case .localPlaylist(let id):
            LocalPlaylistDetailView(playlistId: id)
        case .history:
            HistoryView()
        case .stats:
            StatsView()
        case .wrapped:
            WrappedView()
        case .settings:
            SettingsView()
        case .downloads:
            DownloadsView()
        }
    }
}
