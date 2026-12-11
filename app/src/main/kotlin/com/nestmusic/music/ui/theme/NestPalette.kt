package com.nestmusic.music.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.toArgb

/**
 * Nest Music colour system.
 *
 * A true-black dark theme whose only chromatic voice is the crimson accent: artwork and type
 * carry the identity, not decoration. Neutrals are deliberately narrow (six steps, 2-3% apart)
 * so cards never turn into grey mush, and the accent is reserved for action, so a screen reads
 * at a glance instead of glowing everywhere.
 *
 * Blue replaces red for links and secondary emphasis: crimson on a mid-grey surface falls below
 * 4.5:1, blue holds its contrast at the same weight.
 */
private val OledBlack = Color(0xFF000000)
private val SurfaceLowestDark = Color(0xFF040405)
private val SurfaceLowDark = Color(0xFF0B0B0D)
private val SurfaceDark = Color(0xFF121214)
private val SurfaceHighDark = Color(0xFF191A1D)
private val SurfaceHighestDark = Color(0xFF232427)
private val InkLight = Color(0xFFFFFFFF)
private val InkMutedDark = Color(0xFF9A9AA0)

private val PaperLight = Color(0xFFFFFFFF)
private val GroupedLight = Color(0xFFF2F2F7)
private val InkDark = Color(0xFF111114)
private val InkMutedLight = Color(0xFF6E6E73)

private val NestDarkScheme = darkColorScheme(
    primary = NestAppleRed,
    onPrimary = Color.White,
    primaryContainer = Color(0xFF3A1018),
    onPrimaryContainer = Color(0xFFFFD9DE),
    inversePrimary = NestAppleRedLight,
    secondary = Color(0xFF8E8E95),
    onSecondary = Color(0xFF111114),
    secondaryContainer = Color(0xFF232427),
    onSecondaryContainer = Color.White,
    tertiary = Color(0xFF0A84FF),
    onTertiary = Color.White,
    tertiaryContainer = Color(0xFF102A45),
    onTertiaryContainer = Color(0xFFD6E9FF),
    background = OledBlack,
    onBackground = InkLight,
    surface = OledBlack,
    onSurface = InkLight,
    surfaceVariant = SurfaceHighDark,
    onSurfaceVariant = InkMutedDark,
    surfaceTint = Color.Transparent,
    inverseSurface = InkLight,
    inverseOnSurface = InkDark,
    error = Color(0xFFFF453A),
    onError = Color.White,
    errorContainer = Color(0xFF4F1210),
    onErrorContainer = Color(0xFFFFDAD6),
    outline = Color(0xFF3A3B3F),
    outlineVariant = Color(0xFF26272A),
    scrim = Color.Black,
    surfaceBright = Color(0xFF2B2C30),
    surfaceDim = OledBlack,
    surfaceContainerLowest = SurfaceLowestDark,
    surfaceContainerLow = SurfaceLowDark,
    surfaceContainer = SurfaceDark,
    surfaceContainerHigh = SurfaceHighDark,
    surfaceContainerHighest = SurfaceHighestDark,
)

/**
 * The Apple Music Now Playing palette: the neutral ramp and red secondary this app shipped before
 * the Nest redesign.
 *
 * Only `AppleMusicPlayer` and the `ui/player/nest` components it draws use it, through
 * `nestColorScheme(appleMusicPlayer = true)`. Everything else keeps [NestDarkScheme].
 */
private val AppleMusicDarkScheme =
    NestDarkScheme.copy(
        secondary = NestAppleRed,
        onSecondary = Color.White,
        secondaryContainer = Color(0xFF2C2C2E),
        surfaceVariant = Color(0xFF1C1C1E),
        onSurfaceVariant = Color(0xFF98989F),
        outline = Color(0xFF48484A),
        outlineVariant = Color(0xFF2C2C2E),
        surfaceBright = Color(0xFF343438),
        surfaceContainerLowest = Color(0xFF070708),
        surfaceContainerLow = Color(0xFF0E0E10),
        surfaceContainer = Color(0xFF161618),
        surfaceContainerHigh = Color(0xFF1C1C1E),
        surfaceContainerHighest = Color(0xFF2C2C2E),
    )

private val NestLightScheme = lightColorScheme(
    primary = NestAppleRed,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFFFE2E6),
    onPrimaryContainer = Color(0xFF3D000B),
    inversePrimary = NestAppleRedLight,
    secondary = Color(0xFF6E6E73),
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFEBEBF0),
    onSecondaryContainer = InkDark,
    tertiary = Color(0xFF007AFF),
    onTertiary = Color.White,
    tertiaryContainer = Color(0xFFDCEBFF),
    onTertiaryContainer = Color(0xFF00264D),
    background = PaperLight,
    onBackground = InkDark,
    surface = PaperLight,
    onSurface = InkDark,
    surfaceVariant = GroupedLight,
    onSurfaceVariant = InkMutedLight,
    surfaceTint = Color.Transparent,
    inverseSurface = InkDark,
    inverseOnSurface = InkLight,
    error = Color(0xFFFF3B30),
    onError = Color.White,
    errorContainer = Color(0xFFFFDAD6),
    onErrorContainer = Color(0xFF410002),
    outline = Color(0xFFC7C7CC),
    outlineVariant = Color(0xFFE5E5EA),
    scrim = Color.Black,
    surfaceBright = Color.White,
    surfaceDim = GroupedLight,
    surfaceContainerLowest = Color.White,
    surfaceContainerLow = Color(0xFFF7F7FA),
    surfaceContainer = GroupedLight,
    surfaceContainerHigh = Color(0xFFEAEAEF),
    surfaceContainerHighest = Color(0xFFE0E0E6),
)

/** Apple Music player, light theme: the pre-redesign red secondary, nothing else differs. */
private val AppleMusicLightScheme = NestLightScheme.copy(secondary = NestAppleRed)

fun nestColorScheme(
    darkTheme: Boolean,
    accent: Color,
    pureBlack: Boolean,
    /**
     * Apple Music Now Playing only. Selects the pre-redesign dark ramp for that screen; the rest of
     * the app must leave it false.
     */
    appleMusicPlayer: Boolean = false,
): ColorScheme {
    val base =
        when {
            appleMusicPlayer && darkTheme -> AppleMusicDarkScheme
            appleMusicPlayer -> AppleMusicLightScheme
            darkTheme -> NestDarkScheme
            else -> NestLightScheme
        }
    val tinted = if (isDesignedAccent(accent)) {
        base
    } else {
        val onAccent = if (accent.luminance() > 0.62f) InkDark else Color.White
        base.copy(
            primary = accent,
            onPrimary = onAccent,
            primaryContainer = blend(accent, base.surfaceContainerHigh, 0.76f),
            onPrimaryContainer = if (darkTheme) InkLight else InkDark,
            inversePrimary = accent,
            surfaceTint = Color.Transparent,
        )
    }
    return if (darkTheme && pureBlack) {
        tinted.copy(
            surface = Color.Black,
            background = Color.Black,
            surfaceDim = Color.Black,
            // Pure black only collapses the base surface; the container steps stay on the same
            // six-step neutral ramp as the regular dark theme.
            // The Apple Music player predates the Nest ramp, so its pure-black variant keeps the
            // original container steps instead of the ones the rest of the app now uses.
            surfaceContainerLowest = Color.Black,
            surfaceContainerLow = if (appleMusicPlayer) Color(0xFF0A0A0C) else SurfaceLowDark,
            surfaceContainer = if (appleMusicPlayer) Color(0xFF121214) else SurfaceDark,
            surfaceContainerHigh = if (appleMusicPlayer) Color(0xFF1A1A1D) else SurfaceHighDark,
            surfaceContainerHighest = if (appleMusicPlayer) Color(0xFF242428) else SurfaceHighestDark,
            surfaceBright = if (appleMusicPlayer) Color(0xFF2C2C30) else Color(0xFF2B2C30),
        )
    } else {
        tinted
    }
}

private fun isDesignedAccent(color: Color): Boolean {
    val argb = color.toArgb()
    return argb == DefaultThemeColor.toArgb() ||
        argb == LegacyThemeColor.toArgb() ||
        argb == Color(0xFFF97316).toArgb() ||
        argb == Color(0xFFFB8016).toArgb() ||
        argb == NestAppleRed.toArgb() ||
        argb == NestAppleRedLight.toArgb()
}

private fun blend(from: Color, to: Color, amount: Float): Color {
    val t = amount.coerceIn(0f, 1f)
    return Color(
        red = from.red * (1f - t) + to.red * t,
        green = from.green * (1f - t) + to.green * t,
        blue = from.blue * (1f - t) + to.blue * t,
        alpha = 1f,
    )
}
