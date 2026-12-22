//
//  SettingsView.swift
//  Nest Music
//
//  Every preference is persisted through AppSettings and wired to real
//  behaviour: theme, accent, player style, radio queue, Wrapped, downloads
//  and the Listen Together server, username and moderation options.
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadStore
    @EnvironmentObject private var client: ListenTogetherClient
    @Environment(\.nestColors) private var colors

    @State private var showClearDataConfirm = false
    @State private var newBlockedName = ""

    var body: some View {
        Form {
            appearanceSection
            playbackSection
            librarySection
            listenTogetherSection
            blockedUsersSection
            aboutSection
        }
        .scrollContentBackground(.hidden)
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            normalizeServerUrl()
        }
        .alert("Clear listening data?", isPresented: $showClearDataConfirm) {
            Button("Clear", role: .destructive) {
                library.clearListeningData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("History and stats are removed from this device. Likes, playlists, downloads and settings are kept.")
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section {
            Picker("Theme", selection: $settings.themeMode) {
                ForEach(ThemeMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(colors.surfaceContainer)

            Toggle("Pure black dark theme", isOn: $settings.pureBlack)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)

            VStack(alignment: .leading, spacing: 10) {
                Text("Accent color")
                    .font(.subheadline)
                    .foregroundColor(colors.onSurface)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(AccentOption.allCases) { option in
                            Button {
                                settings.accent = option
                            } label: {
                                Circle()
                                    .fill(option.color)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(.white)
                                            .opacity(settings.accent == option ? 1 : 0)
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(colors.onSurface, lineWidth: settings.accent == option ? 2 : 0)
                                            .padding(-4)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.label)
                        }
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 2)
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(colors.surfaceContainer)

            Picker("Player style", selection: $settings.playerStyle) {
                ForEach(PlayerStyle.allCases) { style in
                    Text(style.label).tag(style)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(colors.surfaceContainer)

            Toggle("Liquid glass mini player", isOn: $settings.liquidGlass)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)
        } header: {
            Text("Appearance")
        } footer: {
            Text("Pure black keeps the OLED background true black. The accent recolors buttons, sliders and highlights across the app.")
                .foregroundColor(colors.secondary)
        }
    }

    // MARK: - Playback

    private var playbackSection: some View {
        Section {
            Toggle("Auto radio queue", isOn: $settings.autoRadioQueue)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)
        } header: {
            Text("Playback")
        } footer: {
            Text("When a single song ends, Nest Music keeps playing similar tracks from YouTube Music radio. Albums and playlists always use their own queue.")
                .foregroundColor(colors.secondary)
        }
    }

    // MARK: - Library & data

    private var librarySection: some View {
        Section {
            NavigationLink(value: AppRoute.downloads) {
                HStack {
                    Label("Downloads", systemImage: "arrow.down.circle")
                    Spacer()
                    if !downloads.downloads.isEmpty {
                        Text(downloads.formattedSize)
                            .font(.caption)
                            .foregroundColor(colors.secondary)
                    }
                }
            }
            .listRowBackground(colors.surfaceContainer)

            Toggle("Wrapped reminder", isOn: $settings.wrappedReminder)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)

            NavigationLink(value: AppRoute.wrapped) {
                Label("Open Wrapped \(String(AppSettings.wrappedYear()))", systemImage: "sparkles")
            }
            .listRowBackground(colors.surfaceContainer)

            Button(role: .destructive) {
                showClearDataConfirm = true
            } label: {
                Label("Clear listening data", systemImage: "trash")
            }
            .listRowBackground(colors.surfaceContainer)
        } header: {
            Text("Library & data")
        } footer: {
            Text("Downloads live in the app's storage on this device. Clearing listening data removes history and stats only.")
                .foregroundColor(colors.secondary)
        }
    }

    // MARK: - Listen Together

    private var listenTogetherSection: some View {
        Section {
            TextField("Username", text: $settings.listenTogetherUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(client.isInRoom)
                .listRowBackground(colors.surfaceContainer)

            TextField("Server URL", text: $settings.listenTogetherServerUrl)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .onSubmit { normalizeServerUrl() }
                .listRowBackground(colors.surfaceContainer)

            Toggle("Sync room volume", isOn: $settings.listenTogetherSyncVolume)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)

            Toggle("Auto-approve join requests", isOn: $settings.listenTogetherAutoApprove)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)

            Toggle("Auto-approve song suggestions", isOn: $settings.listenTogetherAutoApproveSuggestions)
                .tint(colors.primary)
                .listRowBackground(colors.surfaceContainer)

            if client.isInRoom {
                Button("Leave current room") {
                    client.leaveRoom()
                }
                .foregroundColor(colors.error)
                .listRowBackground(colors.surfaceContainer)
            }
        } header: {
            Text("Listen Together")
        } footer: {
            Text(client.isInRoom
                 ? "Leave the room before changing your username or server."
                 : "The username and server are used the next time you create or join a room. The default server is shared with the Android app.")
                .foregroundColor(colors.secondary)
        }
    }

    private var blockedUsersSection: some View {
        Section {
            if settings.blockedListenTogetherUsers.isEmpty {
                Text("No blocked users")
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .listRowBackground(colors.surfaceContainer)
            } else {
                ForEach(settings.blockedListenTogetherUsers, id: \.self) { name in
                    HStack {
                        Text(name)
                            .foregroundColor(colors.onSurface)
                        Spacer()
                        Button("Unblock") {
                            settings.unblockListenTogetherUser(name)
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    .listRowBackground(colors.surfaceContainer)
                }
                .onDelete { offsets in
                    for offset in offsets.sorted(by: >) where settings.blockedListenTogetherUsers.indices.contains(offset) {
                        settings.unblockListenTogetherUser(settings.blockedListenTogetherUsers[offset])
                    }
                }
            }

            HStack {
                TextField("Block username", text: $newBlockedName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Block") {
                    settings.blockListenTogetherUser(newBlockedName)
                    newBlockedName = ""
                }
                .disabled(newBlockedName.trimmed.isEmpty)
            }
            .listRowBackground(colors.surfaceContainer)
        } header: {
            Text("Blocked users")
        } footer: {
            Text("Blocked usernames are automatically rejected when they ask to join your rooms.")
                .foregroundColor(colors.secondary)
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Version")
                Spacer()
                Text("1.0.2 (153)")
                    .foregroundColor(colors.secondary)
            }
            .listRowBackground(colors.surfaceContainer)

            HStack {
                Text("Playback")
                Spacer()
                Text("AVPlayer")
                    .foregroundColor(colors.secondary)
            }
            .listRowBackground(colors.surfaceContainer)

            Text("Nest Music for iOS. Search, streaming and metadata use YouTube Music's public InnerTube endpoints; lyrics are provided by LRCLIB. Not affiliated with YouTube or Google.")
                .font(.footnote)
                .foregroundColor(colors.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .listRowBackground(colors.surfaceContainer)
        } header: {
            Text("About")
        }
    }

    private func normalizeServerUrl() {
        let trimmed = settings.listenTogetherServerUrl.trimmed
        let value = trimmed.isEmpty ? AppSettings.defaultListenTogetherServer : trimmed
        if settings.listenTogetherServerUrl != value {
            settings.listenTogetherServerUrl = value
        }
    }
}
