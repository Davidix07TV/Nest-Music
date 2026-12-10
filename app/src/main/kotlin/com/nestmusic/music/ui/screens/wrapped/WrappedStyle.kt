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
import com.nestmusic.music.ui.theme.SFProDisplayFamily

/**
 * Nest Wrapped look: an OLED black page with one soft crimson bloom, titles set in the
 * app typeface and thin hairline rules instead of floating shapes or outlined display
 * numbers. The accent is the same #FA2D48 used everywhere else in the app.
 */
@Immutable
object WrappedStyle {
    val Ink = Color(0xFFF7F7F9)
    val InkMuted = Color(0xFF9A9AA2)
    val InkFaint = Color(0xFF5E5E66)
    val Hairline = Color(0xFF2A2A2E)
    val SurfaceRaised = Color(0xFF1C1C1E)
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
            fontFamily = SFProDisplayFamily,
            fontWeight = FontWeight.SemiBold,
            letterSpacing = 1.6.sp,
            fontSize = 12.sp,
            color = InkMuted,
        )

    @Composable
    fun title(): TextStyle =
        MaterialTheme.typography.headlineMedium.copy(
            fontFamily = SFProDisplayFamily,
            fontWeight = FontWeight.Bold,
            letterSpacing = (-0.6).sp,
            lineHeight = 32.sp,
            color = Ink,
        )

    @Composable
    fun displayNumber(): TextStyle =
        MaterialTheme.typography.displayLarge.copy(
            fontFamily = SFProDisplayFamily,
            fontWeight = FontWeight.Bold,
            letterSpacing = (-2.4).sp,
            color = Ink,
        )

    @Composable
    fun body(): TextStyle =
        MaterialTheme.typography.bodyLarge.copy(
            fontFamily = SFProDisplayFamily,
            color = InkMuted,
            lineHeight = 23.sp,
        )

    @Composable
    fun caption(): TextStyle =
        MaterialTheme.typography.bodySmall.copy(
            fontFamily = SFProDisplayFamily,
            color = InkMuted,
        )
}
