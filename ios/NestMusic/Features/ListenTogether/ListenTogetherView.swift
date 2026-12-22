//
//  ListenTogetherView.swift
//  Nest Music
//
//  Listen Together lobby and room: create or join with an 8-character code,
//  host controls, listener list, join requests, song suggestions, synced
//  playback and room queue.
//

import SwiftUI
import UIKit

struct ListenTogetherView: View {
    @EnvironmentObject private var client: ListenTogetherClient
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var engine: PlaybackEngine
    @Environment(\.nestColors) private var colors

    @State private var username = ""
    @State private var roomCode = ""
    @State private var showLeaveConfirm = false
    @State private var copied = false
    @State private var suggestedTrackId: String?

    var body: some View {
        ScrollView {
            Group {
                if let room = client.room {
                    roomContent(room)
                } else {
                    lobbyContent
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(colors.background.ignoresSafeArea())
        .navigationTitle("Listen Together")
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
        .onAppear {
            if username.isEmpty {
                username = settings.listenTogetherUsername
            }
        }
        .onChange(of: username) { newValue in
            let trimmed = newValue.trimmed
            if settings.listenTogetherUsername != trimmed {
                settings.listenTogetherUsername = trimmed
            }
        }
        .task {
            client.resumeSessionIfAvailable()
        }
        .alert("Leave room?", isPresented: $showLeaveConfirm) {
            Button("Leave", role: .destructive) {
                client.leaveRoom()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Playback returns to your own device.")
        }
    }

    // MARK: - Shared bits

    private var isBusy: Bool {
        client.connectionState == .connecting || client.connectionState == .reconnecting
    }

    private var canSubmit: Bool {
        !username.trimmed.isEmpty && !isBusy
    }

    private var statusColor: Color {
        switch client.connectionState {
        case .connected: return .green
        case .connecting, .reconnecting: return .orange
        case .error: return colors.error
        case .disconnected: return colors.secondary
        }
    }

    private var statusText: String {
        if let status = client.statusMessage, !status.isEmpty {
            return "\(client.connectionState.label) • \(status)"
        }
        return client.connectionState.label
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(colors.error)
            Text(message)
                .font(.footnote)
                .foregroundColor(colors.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                client.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundColor(colors.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss error")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(colors.error.opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var usernameField: some View {
        TextField("Your name", text: $username)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colors.surfaceContainerHigh)
            )
            .foregroundColor(colors.onSurface)
            .disabled(client.isInRoom)
    }

    // MARK: - Lobby

    private var lobbyContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            lobbyHeader

            if client.hasPersistedSession && client.connectionState != .connected {
                rejoinCard
            }

            if let error = client.errorMessage {
                errorCard(error)
            }

            createRoomCard
            joinRoomCard
            serverFooter
        }
    }

    private var lobbyHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(colors.primary)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(colors.surfaceContainer))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Listen Together")
                        .font(.title2.weight(.bold))
                        .foregroundColor(colors.onSurface)
                    Text("Host a room or join friends and hear the same track at the same time.")
                        .font(.footnote)
                        .foregroundColor(colors.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .lineLimit(2)
                if isBusy {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(colors.primary)
                }
            }
        }
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var rejoinCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("You were in a room recently")
                .font(.headline)
                .foregroundColor(colors.onSurface)
            Text("Reconnect to the last room within 10 minutes and keep your place in it.")
                .font(.footnote)
                .foregroundColor(colors.secondary)
            HStack(spacing: 10) {
                Button {
                    client.resumeSessionIfAvailable()
                } label: {
                    Text("Rejoin room")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.onPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(colors.primary))
                }
                .buttonStyle(.plain)
                .disabled(isBusy)

                Button("Forget session") {
                    client.disconnect()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundColor(colors.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var createRoomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "crown.fill")
                    .foregroundColor(colors.primary)
                Text("Create a room")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
            }
            Text("You become the host: your playback and queue are shared with everyone in the room.")
                .font(.footnote)
                .foregroundColor(colors.secondary)
                .fixedSize(horizontal: false, vertical: true)
            usernameField
            Button {
                client.createRoom(username: username)
            } label: {
                HStack(spacing: 8) {
                    if client.connectionState == .connecting {
                        ProgressView()
                            .tint(colors.onPrimary)
                            .scaleEffect(0.8)
                    }
                    Text("Create room")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundColor(colors.onPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Capsule().fill(colors.primary.opacity(canSubmit ? 1 : 0.4)))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var joinRoomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "headphones")
                    .foregroundColor(colors.primary)
                Text("Join a room")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
            }
            Text("Enter the 8-character code from the host. The host approves who joins.")
                .font(.footnote)
                .foregroundColor(colors.secondary)
                .fixedSize(horizontal: false, vertical: true)

            TextField("ROOM CODE", text: Binding(
                get: { roomCode },
                set: { newValue in
                    roomCode = String(newValue.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(8))
                }
            ))
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .font(.system(.title3, design: .monospaced).weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colors.surfaceContainerHigh)
            )
            .foregroundColor(colors.onSurface)

            Button {
                client.joinRoom(roomCode: roomCode, username: username)
            } label: {
                HStack(spacing: 8) {
                    if isBusy {
                        ProgressView()
                            .tint(colors.onSurface)
                            .scaleEffect(0.8)
                    }
                    Text("Join room")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundColor(colors.onSurface)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Capsule().fill(colors.surfaceContainerHigh))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit || roomCode.count != 8)

            if username.trimmed.isEmpty {
                Text("Enter your name in “Create a room” first; the same name is used to join.")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var serverFooter: some View {
        Text("Server: \(settings.listenTogetherServerUrl)")
            .font(.caption2)
            .foregroundColor(colors.secondary)
            .padding(.horizontal, NestMetrics.gutter)
            .padding(.top, 4)
    }

    // MARK: - Room

    private func roomContent(_ room: LTRoomState) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if client.connectionState == .reconnecting || client.connectionState == .error {
                connectionBanner
            }

            roomCodeCard(room)

            if let error = client.errorMessage, client.connectionState != .error {
                errorCard(error)
            }

            membersCard(room)

            if client.isHost {
                pendingRequestsCard
                pendingSuggestionsCard
            }

            playbackCard(room)

            if !room.queue.isEmpty {
                queueCard(room)
            }

            if client.isGuest, let song = engine.currentSong {
                suggestCard(song)
            }

            leaveButton
        }
    }

    private var connectionBanner: some View {
        HStack(spacing: 10) {
            if client.connectionState == .reconnecting {
                ProgressView()
                    .tint(colors.primary)
                    .scaleEffect(0.8)
            } else {
                Image(systemName: "wifi.exclamationmark")
                    .foregroundColor(colors.error)
            }
            Text(client.statusMessage ?? client.errorMessage ?? "Connection lost.")
                .font(.footnote.weight(.medium))
                .foregroundColor(colors.onSurface)
                .lineLimit(2)
            Spacer(minLength: 4)
            if client.connectionState == .error {
                Button("Reconnect") {
                    client.reconnect()
                }
                .font(.footnote.weight(.semibold))
                .foregroundColor(colors.primary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func formattedRoomCode(_ code: String) -> String {
        guard code.count == 8 else { return code }
        let first = code.prefix(4)
        let second = code.suffix(4)
        return "\(first) \(second)"
    }

    private func roomCodeCard(_ room: LTRoomState) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(client.isHost ? "HOSTING" : "LISTENING AS GUEST")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundColor(colors.primary)
                    Text("Room code")
                        .font(.subheadline)
                        .foregroundColor(colors.secondary)
                }
                Spacer()
                Image(systemName: client.isHost ? "crown.fill" : "headphones")
                    .font(.title2)
                    .foregroundColor(colors.primary)
            }

            Text(formattedRoomCode(room.roomCode))
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundColor(colors.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = room.roomCode
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy code", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.onPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(colors.primary))
                }
                .buttonStyle(.plain)

                ShareLink(item: "Join my Listen Together room on Nest Music. Room code: \(room.roomCode)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.onSurface)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(colors.surfaceContainerHigh))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }

            Text("\(room.users.filter(\.isConnected).count) of \(room.users.count) listener\(room.users.count == 1 ? "" : "s") connected")
                .font(.caption)
                .foregroundColor(colors.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func membersCard(_ room: LTRoomState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Listeners")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
                Spacer()
                Text("\(room.users.count)")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
            }

            ForEach(room.users) { user in
                HStack(spacing: 10) {
                    Circle()
                        .fill(user.isConnected ? Color.green : colors.outline)
                        .frame(width: 8, height: 8)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(user.username)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(colors.onSurface)
                                .lineLimit(1)
                            if user.userId == client.userId {
                                Text("You")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(colors.primary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(colors.primaryContainer))
                            }
                            if user.isHost {
                                Image(systemName: "crown.fill")
                                    .font(.caption2)
                                    .foregroundColor(colors.primary)
                            }
                        }
                        Text(user.isConnected ? (user.isHost ? "Host" : "Listener") : "Disconnected")
                            .font(.caption)
                            .foregroundColor(colors.secondary)
                    }

                    Spacer(minLength: 4)

                    if client.isHost && user.userId != client.userId {
                        Menu {
                            Button {
                                client.transferHost(to: user)
                            } label: {
                                Label("Make host", systemImage: "crown")
                            }
                            Button(role: .destructive) {
                                client.kickUser(user, reason: "Removed by host")
                            } label: {
                                Label("Remove from room", systemImage: "person.badge.minus")
                            }
                            Button(role: .destructive) {
                                settings.blockListenTogetherUser(user.username)
                                if user.isConnected {
                                    client.kickUser(user, reason: "You are blocked")
                                }
                            } label: {
                                Label("Block user", systemImage: "hand.raised")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.headline)
                                .foregroundColor(colors.secondary)
                                .frame(width: 32, height: 32)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var pendingRequestsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Join requests")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
                Spacer()
                Toggle("Auto", isOn: $settings.listenTogetherAutoApprove)
                    .labelsHidden()
                    .tint(colors.primary)
                    .scaleEffect(0.85)
            }

            if client.pendingJoinRequests.isEmpty {
                Text("No pending requests.")
                    .font(.footnote)
                    .foregroundColor(colors.secondary)
            } else {
                ForEach(client.pendingJoinRequests) { request in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(request.username)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(colors.onSurface)
                                .lineLimit(1)
                            Text("wants to join")
                                .font(.caption)
                                .foregroundColor(colors.secondary)
                        }
                        Spacer(minLength: 4)
                        Button("Reject") {
                            client.rejectJoin(request)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(colors.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(colors.surfaceContainerHigh))

                        Button("Approve") {
                            client.approveJoin(request)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(colors.onPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(colors.primary))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var pendingSuggestionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Song suggestions")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
                Spacer()
                Toggle("Auto", isOn: $settings.listenTogetherAutoApproveSuggestions)
                    .labelsHidden()
                    .tint(colors.primary)
                    .scaleEffect(0.85)
            }

            if client.pendingSuggestions.isEmpty {
                Text("No pending suggestions.")
                    .font(.footnote)
                    .foregroundColor(colors.secondary)
            } else {
                ForEach(client.pendingSuggestions) { suggestion in
                    HStack(spacing: 10) {
                        ArtworkView(url: suggestion.trackInfo.thumbnail, cornerRadius: 6, maxDimension: 160)
                            .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(suggestion.trackInfo.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(colors.onSurface)
                                .lineLimit(1)
                            Text("from \(suggestion.fromUsername) • \(suggestion.trackInfo.artist)")
                                .font(.caption)
                                .foregroundColor(colors.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Button("Reject") {
                            client.rejectSuggestion(suggestion)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(colors.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(colors.surfaceContainerHigh))

                        Button("Add") {
                            client.approveSuggestion(suggestion)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(colors.onPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(colors.primary))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func playbackCard(_ room: LTRoomState) -> some View {
        let currentTrack = room.currentTrack ?? engine.currentSong.map { LTTrackInfo(song: $0) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Now playing")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
                Spacer()
                Text(room.isPlaying ? "Playing" : "Paused")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(room.isPlaying ? colors.primary : colors.secondary)
            }

            if let track = currentTrack {
                HStack(spacing: 12) {
                    ArtworkView(url: track.thumbnail, cornerRadius: 10, maxDimension: 300)
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(colors.onSurface)
                            .lineLimit(2)
                        Text(track.artist)
                            .font(.caption)
                            .foregroundColor(colors.secondary)
                            .lineLimit(1)
                        if let by = track.suggestedBy, !by.isEmpty {
                            Text("Suggested by \(by)")
                                .font(.caption2)
                                .foregroundColor(colors.primary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                Text(client.isHost
                     ? "Start a song from Home, Search or Library. Everyone in the room will hear it."
                     : "Waiting for the host to play something.")
                    .font(.footnote)
                    .foregroundColor(colors.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if client.isHost {
                HStack(spacing: 12) {
                    Button {
                        engine.previous()
                    } label: {
                        Image(systemName: "backward.fill")
                            .foregroundColor(colors.onSurface)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(colors.surfaceContainerHigh))
                    }
                    .buttonStyle(.plain)
                    .disabled(engine.currentSong == nil)

                    Button {
                        engine.togglePlayPause()
                    } label: {
                        ZStack {
                            Circle().fill(colors.primary)
                            if engine.isLoading {
                                ProgressView()
                                    .tint(colors.onPrimary)
                                    .scaleEffect(0.75)
                            } else {
                                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                                    .foregroundColor(colors.onPrimary)
                            }
                        }
                        .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.plain)
                    .disabled(engine.currentSong == nil || engine.isLoading)

                    Button {
                        engine.next()
                    } label: {
                        Image(systemName: "forward.fill")
                            .foregroundColor(colors.onSurface)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(colors.surfaceContainerHigh))
                    }
                    .buttonStyle(.plain)
                    .disabled(engine.currentSong == nil)

                    Spacer(minLength: 4)

                    Text("You drive playback for everyone")
                        .font(.caption2)
                        .foregroundColor(colors.secondary)
                        .multilineTextAlignment(.trailing)
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundColor(colors.primary)
                    Text("Playback follows the host. Open the player to read lyrics and see the queue.")
                        .font(.footnote)
                        .foregroundColor(colors.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func queueCard(_ room: LTRoomState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Up next")
                    .font(.headline)
                    .foregroundColor(colors.onSurface)
                Spacer()
                Text("\(room.queue.count)")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
            }

            ForEach(Array(room.queue.prefix(12).enumerated()), id: \.offset) { index, track in
                HStack(spacing: 10) {
                    Text("\(index + 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(colors.secondary)
                        .frame(width: 20, alignment: .trailing)
                    ArtworkView(url: track.thumbnail, cornerRadius: 6, maxDimension: 160)
                        .frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(colors.onSurface)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.caption)
                            .foregroundColor(colors.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }

            if room.queue.count > 12 {
                Text("+ \(room.queue.count - 12) more in the queue")
                    .font(.caption)
                    .foregroundColor(colors.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colors.surfaceContainer)
        )
        .padding(.horizontal, NestMetrics.gutter)
    }

    private func suggestCard(_ song: Song) -> some View {
        let sent = suggestedTrackId == song.videoId
        return Button {
            client.suggestTrack(song)
            suggestedTrackId = song.videoId
            let trackId = song.videoId
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                if suggestedTrackId == trackId {
                    suggestedTrackId = nil
                }
            }
        } label: {
            Label(
                sent ? "Suggestion sent" : "Suggest “\(song.title)” to the host",
                systemImage: sent ? "checkmark.circle" : "plus.bubble"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundColor(colors.onSurface)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(colors.surfaceContainerHigh)
            )
        }
        .buttonStyle(.plain)
        .disabled(sent)
        .padding(.horizontal, NestMetrics.gutter)
    }

    private var leaveButton: some View {
        Button {
            showLeaveConfirm = true
        } label: {
            Label("Leave room", systemImage: "rectangle.portrait.and.arrow.right")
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
}
