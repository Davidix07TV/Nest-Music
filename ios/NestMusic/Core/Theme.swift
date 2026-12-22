//
//  Theme.swift
//  Nest Music
//
//  Nest 26 colour system: true-black dark surfaces, one crimson accent and
//  narrow neutral steps, matching the Android palette.
//

import Foundation
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }

    init(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(hex: UInt32(value & 0xFFFFFF))
    }
}

enum ThemeMode: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum PlayerStyle: String, CaseIterable, Identifiable, Codable {
    case nest
    case appleMusic

    var id: String { rawValue }

    var label: String {
        switch self {
        case .nest: return "Nest"
        case .appleMusic: return "Apple Music"
        }
    }
}

enum AccentOption: String, CaseIterable, Identifiable {
    case nestRed = "FA2D48"
    case rose = "FF375F"
    case coral = "ED5564"
    case orange = "F97316"
    case amber = "FF9F0A"
    case green = "30D158"
    case blue = "0A84FF"
    case indigo = "5E5CE6"
    case purple = "BF5AF2"

    var id: String { rawValue }
    var color: Color { Color(hexString: rawValue) }

    var label: String {
        switch self {
        case .nestRed: return "Nest Red"
        case .rose: return "Rose"
        case .coral: return "Coral"
        case .orange: return "Orange"
        case .amber: return "Amber"
        case .green: return "Green"
        case .blue: return "Blue"
        case .indigo: return "Indigo"
        case .purple: return "Purple"
        }
    }
}

struct NestColors {
    let primary: Color
    let onPrimary: Color
    let primaryContainer: Color
    let onPrimaryContainer: Color
    let secondary: Color
    let onSecondary: Color
    let background: Color
    let onBackground: Color
    let surface: Color
    let onSurface: Color
    let surfaceContainer: Color
    let surfaceContainerHigh: Color
    let surfaceContainerHighest: Color
    let outline: Color
    let outlineVariant: Color
    let tertiary: Color
    let error: Color
    let isDark: Bool
}

enum NestPalette {
    static let seed = Color(hex: 0xFA2D48)

    static let light = NestColors(
        primary: seed,
        onPrimary: .white,
        primaryContainer: Color(hex: 0xFFE2E6),
        onPrimaryContainer: Color(hex: 0x3D000B),
        secondary: Color(hex: 0x6E6E73),
        onSecondary: .white,
        background: Color(hex: 0xFFFFFF),
        onBackground: Color(hex: 0x111114),
        surface: Color(hex: 0xFFFFFF),
        onSurface: Color(hex: 0x111114),
        surfaceContainer: Color(hex: 0xF2F2F7),
        surfaceContainerHigh: Color(hex: 0xEAEAEF),
        surfaceContainerHighest: Color(hex: 0xE0E0E6),
        outline: Color(hex: 0xC7C7CC),
        outlineVariant: Color(hex: 0xE5E5EA),
        tertiary: Color(hex: 0x007AFF),
        error: Color(hex: 0xFF3B30),
        isDark: false
    )

    static let dark = NestColors(
        primary: seed,
        onPrimary: .white,
        primaryContainer: Color(hex: 0x3A1018),
        onPrimaryContainer: Color(hex: 0xFFD9DE),
        secondary: Color(hex: 0x9A9AA0),
        onSecondary: Color(hex: 0x111114),
        background: Color(hex: 0x000000),
        onBackground: Color(hex: 0xFFFFFF),
        surface: Color(hex: 0x000000),
        onSurface: Color(hex: 0xFFFFFF),
        surfaceContainer: Color(hex: 0x121214),
        surfaceContainerHigh: Color(hex: 0x191A1D),
        surfaceContainerHighest: Color(hex: 0x232427),
        outline: Color(hex: 0x3A3B3F),
        outlineVariant: Color(hex: 0x26272A),
        tertiary: Color(hex: 0x0A84FF),
        error: Color(hex: 0xFF453A),
        isDark: true
    )
}

/// Resolve the palette for a color scheme, optional pure-black background and accent.
func nestColors(for colorScheme: ColorScheme, pureBlack: Bool = true, accent: Color = NestPalette.seed) -> NestColors {
    let base = colorScheme == .dark ? NestPalette.dark : NestPalette.light
    let background = (colorScheme == .dark && pureBlack) ? Color.black : base.background
    let surface = (colorScheme == .dark && pureBlack) ? Color.black : base.surface

    return NestColors(
        primary: accent,
        onPrimary: .white,
        primaryContainer: colorScheme == .dark ? Color(hex: 0x2A1218) : Color(hex: 0xFFE2E6),
        onPrimaryContainer: colorScheme == .dark ? Color(hex: 0xFFD9DE) : Color(hex: 0x3D000B),
        secondary: base.secondary,
        onSecondary: base.onSecondary,
        background: background,
        onBackground: base.onBackground,
        surface: surface,
        onSurface: base.onSurface,
        surfaceContainer: base.surfaceContainer,
        surfaceContainerHigh: base.surfaceContainerHigh,
        surfaceContainerHighest: base.surfaceContainerHighest,
        outline: base.outline,
        outlineVariant: base.outlineVariant,
        tertiary: base.tertiary,
        error: base.error,
        isDark: colorScheme == .dark
    )
}

private struct NestColorsKey: EnvironmentKey {
    static let defaultValue: NestColors = NestPalette.light
}

extension EnvironmentValues {
    var nestColors: NestColors {
        get { self[NestColorsKey.self] }
        set { self[NestColorsKey.self] = newValue }
    }
}

extension View {
    /// Applies the Nest palette, driven by the selected appearance settings.
    func nestTheme(settings: AppSettings) -> some View {
        modifier(NestThemeModifier(settings: settings))
    }

    /// Backwards-compatible overload for previews and simple hosts.
    func nestTheme(pureBlack: Bool = true) -> some View {
        modifier(NestThemeModifier(pureBlack: pureBlack))
    }
}

private struct NestThemeModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var settings: AppSettings
    let pureBlackOverride: Bool?

    init(settings: AppSettings) {
        self.settings = settings
        self.pureBlackOverride = nil
    }

    init(pureBlack: Bool) {
        self.settings = AppSettings.shared
        self.pureBlackOverride = pureBlack
    }

    func body(content: Content) -> some View {
        let pureBlack = pureBlackOverride ?? settings.pureBlack
        return content.environment(
            \.nestColors,
            nestColors(for: colorScheme, pureBlack: pureBlack, accent: settings.accent.color)
        )
    }
}

/// Shared corner and spacing scale, mirroring Android's NestLayout.
enum NestMetrics {
    static let gutter: CGFloat = 20
    static let sectionGap: CGFloat = 28
    static let coverRadius: CGFloat = 12
    static let rowRadius: CGFloat = 16
    static let cardRadius: CGFloat = 18
    static let sheetRadius: CGFloat = 28
    static let listCover: CGFloat = 48
}
