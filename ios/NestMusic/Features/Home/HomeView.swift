//
//  HomeView.swift
//  Nest Music
//
//  Nest 26 home: hero with resume card, quick actions, Wrapped card, mood chips
//  and YouTube Music shelves.
//

import SwiftUI

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var page: HomePage?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var loaded = false
    private var requestToken = 0

    func loadIfNeeded() async {
        guard !loaded, !isLoading else { return }
        await load(params: nil)
    }

    func load(params: String?) async {
        requestToken += 1
        let token = requestToken
        isLoading = true
        errorMessage = nil
        do {
            let result = try await InnerTubeClient.shared.homePage(params: params)
            guard token == requestToken else { return }
            page = result
            loaded = true
        } catch {
            guard token == requestToken else { return }
            if page == nil {
                errorMessage = error.localizedDescription
            } else {
                errorMessage = "Could not refresh: \(error.localizedDescription)"
            }
        }
        if token == requestToken {
            isLoading = false
        }
    }
}

struct HomeView: View {
    let onOpenPlayer: () -> Void
    let onOpenSearch: () -> Void

    @EnvironmentObject private var engine: PlaybackEngine
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.nestColors) private var colors
    @StateObject private var vm = HomeViewModel()
    @State private var selectedChipTitle: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: NestMetrics.sectionGap) {
                hero

                if settings.shouldOfferWrappedCard {
                    wrappedCard
                }

                if let page = vm.page {
                    if !page.chips.isEmpty {
                        chipRow(page.chips)
                    }
                    if let error = vm.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(colors.secondary)
                            .padding(.horizontal, NestMetrics.gutter)
                    }
                    if vm.isLoading {
                        ProgressView()
                            .tint(colors.primary)
                            .frame(maxWidth: .infinity)
                    }
                    ForEach(page.shelves) { shelf in
                        ShelfView(shelf: shelf) { song in
                            engine.play(song)
                        }
                    }
                    if page.shelves.isEmpty && !vm.isLoading {
                        MessageView(
                            icon: "sparkles",
                            title: "Nothing to show yet",
                            message: "Pull to refresh or choose another mood.",
                            retryTitle: "Refresh"
                        ) {
                            Task { await reload() }
                        }
                    }
                } else if vm.isLoading {
                    LoadingView(label: "Loading your home…")
                        .padding(.top, 36)
                } else if let error = vm.errorMessage {
                    MessageView(
                        icon: "wifi.exclamationmark",
                        title: "Could not load Home",
                        message: error,
                        retryTitle: "Try again"
                    ) {
                        Task { await vm.load(params: currentParams) }
                    }
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(value: AppRoute.settings) {
                    Image(systemName: "gearshape")
                        .foregroundColor(colors.onSurface)
                }
                .accessibilityLabel("Settings")
            }
        }
        .task { await vm.loadIfNeeded() }
        .refreshable { await reload() }
    }

    private var currentParams: String? {
        guard let selectedChipTitle else { return nil }
        return vm.page?.chips.first(where: { $0.title == selectedChipTitle })?.params
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(greeting)
                        .font(.subheadline)
                        .foregroundColor(colors.secondary)
                    Text("Nest Music")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(colors.onSurface)
                }
                Spacer()
                Image(systemName: "waveform")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundColor(colors.primary)
            }

            if let song = engine.currentSong {
                Button(action: onOpenPlayer) {
                    resumeCard(song)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                NavigationLink(value: AppRoute.history) {
                    QuickActionLabel(title: "History", icon: "clock.arrow.circlepath")
                }
                .buttonStyle(.plain)

                NavigationLink(value: AppRoute.stats) {
                    QuickActionLabel(title: "Stats", icon: "chart.bar.fill")
                }
                .buttonStyle(.plain)

                NavigationLink(value: AppRoute.wrapped) {
                    QuickActionLabel(title: "Wrapped", icon: "sparkles")
                }
                .buttonStyle(.plain)

                Button(action: onOpenSearch) {
                    QuickActionLabel(title: "Search", icon: "magnifyingglass")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func resumeCard(_ song: Song) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: song.thumbnail, cornerRadius: 10, maxDimension: 200)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.isLoading ? "Loading…" : "Continue listening")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(colors.primary)
                Text(song.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                Text(song.subtitle)
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if engine.isLoading {
                ProgressView()
                    .tint(colors.primary)
            } else {
                Image(systemName: engine.isLocked ? "lock.circle.fill" : (engine.isPlaying ? "pause.circle.fill" : "play.circle.fill"))
                    .font(.system(size: 34))
                    .foregroundColor(colors.primary)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(colors.outlineVariant, lineWidth: 1)
        )
    }

    private var wrappedCard: some View {
        let year = AppSettings.wrappedYear()
        return ZStack(alignment: .topTrailing) {
            NavigationLink(value: AppRoute.wrapped) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NEST MUSIC WRAPPED")
                            .font(.caption2.weight(.bold))
                            .tracking(1.4)
                            .foregroundColor(.white.opacity(0.78))
                        Text("Your \(String(year)) in music")
                            .font(.title3.weight(.bold))
                            .foregroundColor(.white)
                        Text("Minutes, top songs, albums and artists")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.82))
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white)
                        .padding(.trailing, 6)
                }
                .padding(18)
                .background(
                    LinearGradient(
                        colors: [colors.primary, Color.black],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: NestMetrics.cardRadius, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                settings.markWrappedSeen()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white)
                    .padding(8)
                    .background(Circle().fill(Color.black.opacity(0.35)))
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel("Dismiss Wrapped card")
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func chipRow(_ chips: [HomeChip]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                NestChip(title: "All", isSelected: selectedChipTitle == nil) {
                    chooseChip(nil)
                }
                ForEach(chips) { chip in
                    NestChip(title: chip.title, isSelected: selectedChipTitle == chip.title) {
                        chooseChip(selectedChipTitle == chip.title ? nil : chip)
                    }
                }
            }
            .padding(.horizontal, NestMetrics.gutter)
        }
    }

    private func chooseChip(_ chip: HomeChip?) {
        let title = chip?.title
        Task { @MainActor in
            selectedChipTitle = title
            await vm.load(params: chip?.params)
        }
    }

    private func reload() async {
        let params = currentParams
        await vm.load(params: params)
    }
}
