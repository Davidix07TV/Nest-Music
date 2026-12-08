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
 * Squircle scale used by cards, sheets and dialogs. [Shapes.extraSmall] is deliberately a
 * 0dp square: it is what list rows, dividers and edge-to-edge containers fall back to, and
 * those must not pick up a radius. Active covers keep their radius with [coverShape].
 */
val NestShapes = Shapes(
    extraSmall = RoundedCornerShape(0.dp),
    small = RoundedCornerShape(16.dp),
    medium = RoundedCornerShape(22.dp),
    large = RoundedCornerShape(30.dp),
    extraLarge = RoundedCornerShape(40.dp),
)

/** Cover art silhouette: a rounded tile in the logo look, square in the classic one. */
@Composable
fun coverShape(): Shape =
    if (useNestUi()) RoundedCornerShape(20.dp) else RoundedCornerShape(ThumbnailCornerRadius)
