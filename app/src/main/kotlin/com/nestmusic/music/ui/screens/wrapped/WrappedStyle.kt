/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.ui.theme.NestAppleRed
import com.nestmusic.music.ui.theme.OutfitFamily

/**
 * Nest Wrapped look.
 *
 * It belongs to the same family as the rest of the app: the interface typeface (Outfit), the same
 * crimson accent, hairline rules and one low wash in the backdrop. What makes Wrapped itself is
 * the scale — numbers are poster-sized, pages are read one at a time — not a different palette or
 * a different font. Hairlines and a single raised surface are the only separators, so nothing here
 * reads as a stack of decorative cards.
 */
@Immutable
object WrappedStyle {
    val Ink = Color(0xFFF7F7F9)
    val InkMuted = Color(0xFF9A9AA2)
    val InkFaint = Color(0xFF5E5E66)
    val Hairline = Color(0xFF2A2A2E)
    val SurfaceRaised = Color(0xFF161618)

    /**
     * Text/icon colour used *on* the light ink pill. It is the app's black, not pure #000, so a
     * pressed state can still be distinguished from the resting one.
     */
    val OnInk = Color(0xFF0A0A0B)

    val Accent = NestAppleRed

    /** Vertical breathing room around a page: enough for the top chrome and the pager hint. */
    val PageHorizontalPadding = 24.dp
    val PageVerticalPadding = 40.dp

    /** Display metrics never go below this: below it they stop reading as "one number". */
    val NumberMaxSize = 82.sp
    val NumberMinSize = 44.sp

    @Composable
    fun eyebrow(): TextStyle =
        MaterialTheme.typography.labelLarge.copy(
            fontFamily = OutfitFamily,
            fontWeight = FontWeight.Medium,
            letterSpacing = 2.0.sp,
            fontSize = 11.sp,
            color = InkMuted,
        )

    @Composable
    fun title(): TextStyle =
        MaterialTheme.typography.headlineMedium.copy(
            fontFamily = OutfitFamily,
            fontWeight = FontWeight.SemiBold,
            letterSpacing = (-0.5).sp,
            lineHeight = 32.sp,
            color = Ink,
        )

    @Composable
    fun displayNumber(): TextStyle =
        MaterialTheme.typography.displayLarge.copy(
            fontFamily = OutfitFamily,
            fontWeight = FontWeight.SemiBold,
            letterSpacing = (-2.0).sp,
            color = Ink,
        )

    @Composable
    fun body(): TextStyle =
        MaterialTheme.typography.bodyLarge.copy(
            fontFamily = OutfitFamily,
            color = InkMuted,
            lineHeight = 23.sp,
        )

    @Composable
    fun caption(): TextStyle =
        MaterialTheme.typography.bodySmall.copy(
            fontFamily = OutfitFamily,
            color = InkMuted,
        )
}
