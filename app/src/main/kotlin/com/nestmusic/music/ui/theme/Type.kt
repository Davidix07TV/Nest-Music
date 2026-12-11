package com.nestmusic.music.ui.theme

import androidx.compose.material3.Typography
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/**
 * Nest type scale.
 *
 * Two families only:
 * - **Outfit** (variable, already shipped in `res/font/outfit_wght.ttf`) is the interface voice:
 *   geometric, slightly warm, wide enough to stay legible on black at small sizes. Titles drop to
 *   Semibold, because Bold on every line flattens the hierarchy and reads as a template.
 * - **SF Pro Display** is the Apple Music Now Playing voice: that screen was adapted from the
 *   original Apple Music layout, so it keeps the original scale below ([AppleMusicTypography])
 *   instead of following the Nest scale.
 *
 * Tracking is unified around three values: tight for display sizes (-0.6..-1.4), near-zero for
 * body, and slightly positive for uppercase micro-labels. Only four styles are ever used per
 * screen (one display/headline, one title, one body, one label), which is what keeps density
 * readable instead of filling the screen with equally loud text.
 */
private val TitleTracking = (-0.4).sp
private val BodyTracking = 0.0.sp
private val LabelTracking = 0.2.sp

private fun nest(
    size: Int,
    line: Int,
    weight: FontWeight,
    tracking: Float,
) = TextStyle(
    fontFamily = OutfitFamily,
    fontWeight = weight,
    fontSize = size.sp,
    lineHeight = line.sp,
    letterSpacing = tracking.sp,
)

/**
 * The Apple Music Now Playing scale: the SF Pro Display sizing this app shipped before the Nest
 * redesign (display 48 → label 11, bold display titles, near-zero tracking on body).
 *
 * It exists for one screen only — `AppleMusicPlayer` and the `ui/player/nest` components it owns —
 * which was designed against it. Screens using [AppTypography] must not import it: the player is a
 * deliberate exception, not a second design system.
 */
val AppleMusicTypography = Typography(
    displayLarge = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 48.sp, lineHeight = 52.sp, letterSpacing = (-1.1).sp),
    displayMedium = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 38.sp, lineHeight = 42.sp, letterSpacing = (-0.85).sp),
    displaySmall = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 34.sp, lineHeight = 38.sp, letterSpacing = (-0.75).sp),
    headlineLarge = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 31.sp, lineHeight = 36.sp, letterSpacing = (-0.65).sp),
    headlineMedium = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 26.sp, lineHeight = 31.sp, letterSpacing = (-0.5).sp),
    headlineSmall = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 22.sp, lineHeight = 27.sp, letterSpacing = (-0.38).sp),
    titleLarge = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Bold, fontSize = 20.sp, lineHeight = 25.sp, letterSpacing = (-0.32).sp),
    titleMedium = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.SemiBold, fontSize = 16.sp, lineHeight = 21.sp, letterSpacing = (-0.2).sp),
    titleSmall = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, lineHeight = 19.sp, letterSpacing = (-0.12).sp),
    bodyLarge = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 22.sp, letterSpacing = (-0.18).sp),
    bodyMedium = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Normal, fontSize = 14.sp, lineHeight = 19.sp, letterSpacing = (-0.1).sp),
    bodySmall = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Normal, fontSize = 12.sp, lineHeight = 16.sp, letterSpacing = 0.sp),
    labelLarge = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, lineHeight = 18.sp, letterSpacing = (-0.08).sp),
    labelMedium = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Medium, fontSize = 12.sp, lineHeight = 15.sp, letterSpacing = 0.05.sp),
    labelSmall = TextStyle(fontFamily = SFProDisplayFamily, fontWeight = FontWeight.Medium, fontSize = 11.sp, lineHeight = 14.sp, letterSpacing = 0.08.sp),
)

val AppTypography = Typography(
    // Display: reserved for screen-level statements (Wrapped, empty states, big player title).
    displayLarge = nest(46, 50, FontWeight.SemiBold, -1.4f),
    displayMedium = nest(38, 42, FontWeight.SemiBold, -1.2f),
    displaySmall = nest(32, 37, FontWeight.SemiBold, -1.0f),

    // Headlines: screen and section titles.
    headlineLarge = nest(28, 34, FontWeight.SemiBold, -0.8f),
    headlineMedium = nest(24, 30, FontWeight.SemiBold, -0.6f),
    headlineSmall = nest(21, 27, FontWeight.SemiBold, TitleTracking.value),

    // Titles: cards, rows, dialogs.
    titleLarge = nest(19, 24, FontWeight.SemiBold, TitleTracking.value),
    titleMedium = nest(16, 21, FontWeight.Medium, -0.2f),
    titleSmall = nest(14, 19, FontWeight.Medium, -0.1f),

    // Body: metadata, lyrics, descriptions. Normal weight keeps long text calm.
    bodyLarge = nest(16, 23, FontWeight.Normal, BodyTracking.value),
    bodyMedium = nest(14, 20, FontWeight.Normal, BodyTracking.value),
    bodySmall = nest(12, 17, FontWeight.Normal, 0.1f),

    // Labels: buttons, chips, uppercase section eyebrows.
    labelLarge = nest(14, 18, FontWeight.Medium, LabelTracking.value),
    labelMedium = nest(12, 16, FontWeight.Medium, LabelTracking.value),
    labelSmall = nest(11, 14, FontWeight.Medium, 0.4f),
)
