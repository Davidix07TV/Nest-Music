//
//  AppSettings.swift
//  Nest Music
//
//  User preferences persisted in UserDefaults. Every switch in Settings is
//  backed by a property here so nothing is a dead control.
//

import Combine
import Foundation
import SwiftUI

final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    static let defaultListenTogetherServer = "wss://nest-music-listen-together.onrender.com/ws"

    private let defaults = UserDefaults.standard

    @Published var themeMode: ThemeMode = .system {
        didSet { defaults.set(themeMode.rawValue, forKey: Keys.themeMode) }
    }
    @Published var pureBlack: Bool = true {
        didSet { defaults.set(pureBlack, forKey: Keys.pureBlack) }
    }
    @Published var accent: AccentOption = .nestRed {
        didSet { defaults.set(accent.rawValue, forKey: Keys.accent) }
    }
    @Published var playerStyle: PlayerStyle = .nest {
        didSet { defaults.set(playerStyle.rawValue, forKey: Keys.playerStyle) }
    }
    @Published var liquidGlass: Bool = true {
        didSet { defaults.set(liquidGlass, forKey: Keys.liquidGlass) }
    }
    @Published var autoRadioQueue: Bool = true {
        didSet { defaults.set(autoRadioQueue, forKey: Keys.autoRadioQueue) }
    }
    @Published var wrappedReminder: Bool = true {
        didSet { defaults.set(wrappedReminder, forKey: Keys.wrappedReminder) }
    }
    @Published var wrappedSeenYear: Int = 0 {
        didSet { defaults.set(wrappedSeenYear, forKey: Keys.wrappedSeenYear) }
    }
    @Published var listenTogetherUsername: String = "" {
        didSet { defaults.set(listenTogetherUsername, forKey: Keys.listenTogetherUsername) }
    }
    @Published var listenTogetherServerUrl: String = AppSettings.defaultListenTogetherServer {
        didSet { defaults.set(listenTogetherServerUrl, forKey: Keys.listenTogetherServerUrl) }
    }
    @Published var listenTogetherSyncVolume: Bool = true {
        didSet { defaults.set(listenTogetherSyncVolume, forKey: Keys.listenTogetherSyncVolume) }
    }
    @Published var listenTogetherAutoApprove: Bool = false {
        didSet { defaults.set(listenTogetherAutoApprove, forKey: Keys.listenTogetherAutoApprove) }
    }
    @Published var listenTogetherAutoApproveSuggestions: Bool = false {
        didSet { defaults.set(listenTogetherAutoApproveSuggestions, forKey: Keys.listenTogetherAutoApproveSuggestions) }
    }
    @Published var blockedListenTogetherUsers: [String] = [] {
        didSet { defaults.set(blockedListenTogetherUsers, forKey: Keys.blockedListenTogetherUsers) }
    }

    private enum Keys {
        static let themeMode = "nest.themeMode"
        static let pureBlack = "nest.pureBlack"
        static let accent = "nest.accent"
        static let playerStyle = "nest.playerStyle"
        static let liquidGlass = "nest.liquidGlass"
        static let autoRadioQueue = "nest.autoRadioQueue"
        static let wrappedReminder = "nest.wrappedReminder"
        static let wrappedSeenYear = "nest.wrappedSeenYear"
        static let listenTogetherUsername = "nest.listenTogether.username"
        static let listenTogetherServerUrl = "nest.listenTogether.serverUrl"
        static let listenTogetherSyncVolume = "nest.listenTogether.syncVolume"
        static let listenTogetherAutoApprove = "nest.listenTogether.autoApprove"
        static let listenTogetherAutoApproveSuggestions = "nest.listenTogether.autoApproveSuggestions"
        static let blockedListenTogetherUsers = "nest.listenTogether.blockedUsers"
    }

    private init() {
        themeMode = ThemeMode(rawValue: defaults.string(forKey: Keys.themeMode) ?? "") ?? .system
        if defaults.object(forKey: Keys.pureBlack) != nil {
            pureBlack = defaults.bool(forKey: Keys.pureBlack)
        }
        accent = AccentOption(rawValue: defaults.string(forKey: Keys.accent) ?? "") ?? .nestRed
        playerStyle = PlayerStyle(rawValue: defaults.string(forKey: Keys.playerStyle) ?? "") ?? .nest
        if defaults.object(forKey: Keys.liquidGlass) != nil {
            liquidGlass = defaults.bool(forKey: Keys.liquidGlass)
        }
        if defaults.object(forKey: Keys.autoRadioQueue) != nil {
            autoRadioQueue = defaults.bool(forKey: Keys.autoRadioQueue)
        }
        if defaults.object(forKey: Keys.wrappedReminder) != nil {
            wrappedReminder = defaults.bool(forKey: Keys.wrappedReminder)
        }
        wrappedSeenYear = defaults.integer(forKey: Keys.wrappedSeenYear)
        listenTogetherUsername = defaults.string(forKey: Keys.listenTogetherUsername) ?? ""
        let server = defaults.string(forKey: Keys.listenTogetherServerUrl) ?? ""
        listenTogetherServerUrl = server.trimmed.isEmpty ? AppSettings.defaultListenTogetherServer : server
        if defaults.object(forKey: Keys.listenTogetherSyncVolume) != nil {
            listenTogetherSyncVolume = defaults.bool(forKey: Keys.listenTogetherSyncVolume)
        }
        if defaults.object(forKey: Keys.listenTogetherAutoApprove) != nil {
            listenTogetherAutoApprove = defaults.bool(forKey: Keys.listenTogetherAutoApprove)
        }
        if defaults.object(forKey: Keys.listenTogetherAutoApproveSuggestions) != nil {
            listenTogetherAutoApproveSuggestions = defaults.bool(forKey: Keys.listenTogetherAutoApproveSuggestions)
        }
        blockedListenTogetherUsers = defaults.stringArray(forKey: Keys.blockedListenTogetherUsers) ?? []
    }

    /// The Wrapped year: in January it still refers to the year that just ended.
    static func wrappedYear(now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        return month == 1 ? year - 1 : year
    }

    static func isWrappedSeason(now: Date = Date()) -> Bool {
        let month = Calendar.current.component(.month, from: now)
        return month == 12 || month == 1
    }

    var shouldOfferWrappedCard: Bool {
        let year = AppSettings.wrappedYear()
        return wrappedReminder && AppSettings.isWrappedSeason() && wrappedSeenYear != year
    }

    func markWrappedSeen() {
        wrappedSeenYear = AppSettings.wrappedYear()
    }

    func blockListenTogetherUser(_ username: String) {
        let name = username.trimmed
        guard !name.isEmpty, !blockedListenTogetherUsers.contains(name) else { return }
        blockedListenTogetherUsers.append(name)
    }

    func unblockListenTogetherUser(_ username: String) {
        blockedListenTogetherUsers.removeAll { $0 == username }
    }
}
