/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component.shimmer

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.CornerBasedShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp

/**
 * Neutral block silhouette used by generic placeholders. Kept under its old name for the call
 * sites, but never square: Nest has no square corners, skeletons included.
 */
val SquareShape = RoundedCornerShape(6.dp)

/** Silhouette of a cover: a soft tile in the logo look, square in the classic one. */
val CoverShape: CornerBasedShape = RoundedCornerShape(8.dp)

/**
 * Loading skeleton block. Every skeleton goes through this on purpose so placeholders keep
 * the silhouette of the content they replace: rounded like a cover when a [shape] is passed,
 * round like a line of text otherwise.
 */
@Composable
fun SkeletonBlock(
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(4.dp),
) {
    Box(
        modifier =
            modifier
                .clip(shape)
                .background(MaterialTheme.colorScheme.onSurface),
    )
}
