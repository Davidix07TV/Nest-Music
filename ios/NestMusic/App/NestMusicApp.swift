//
//  NestMusicApp.swift
//  Nest Music
//

import SwiftUI

@main
struct NestMusicApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(PlaybackEngine.shared)
                .environmentObject(LibraryStore.shared)
                .environmentObject(DownloadStore.shared)
                .environmentObject(ListenTogetherClient.shared)
                .nestTheme(settings: settings)
                .preferredColorScheme(settings.themeMode.colorScheme)
        }
    }
}
