/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Shapes
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp
import com.nestmusic.music.constants.ThumbnailCornerRadius

/**
 * Shape scale used by cards, sheets and dialogs, driven by [NestCorners].
 *
 * [Shapes.extraSmall] is the small radius (never a square: Nest has no square corners), which is
 * what chips, badges and compact rows fall back to.
 */
val NestShapes = Shapes(
    extraSmall = RoundedCornerShape(10.dp),
    small = RoundedCornerShape(16.dp),
    medium = RoundedCornerShape(NestCorners.card),
    large = RoundedCornerShape(NestCorners.sheet),
    extraLarge = RoundedCornerShape(34.dp),
)

/** Original Nest shape scale, only for the excluded Apple Music player. */
internal val AppleMusicShapes = Shapes(
    extraSmall = RoundedCornerShape(10.dp),
    small = RoundedCornerShape(16.dp),
    medium = RoundedCornerShape(22.dp),
    large = RoundedCornerShape(30.dp),
    extraLarge = RoundedCornerShape(40.dp),
)

/** Cover art silhouette: a rounded tile in the Nest look, square in the classic one. */
@Composable
fun coverShape(): Shape =
    if (LocalOriginalPlayerAppearance.current) {
        RoundedCornerShape(if (useNestUi()) 20.dp else 3.dp)
    } else {
        if (useNestUi()) RoundedCornerShape(NestCorners.cover) else RoundedCornerShape(ThumbnailCornerRadius)
    }
