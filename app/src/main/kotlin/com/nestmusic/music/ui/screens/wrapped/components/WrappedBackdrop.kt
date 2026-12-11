/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import coil3.compose.AsyncImage
import coil3.request.ImageRequest
import coil3.request.crossfade
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle

/**
 * The page backdrop used by every Wrapped slide.
 *
 * A true black page, a very low crimson wash at one edge and, when a cover is available, that
 * cover far behind the content so each slide is tinted by the music it talks about. The wash is a
 * linear falloff rather than a radial glow: it reads as light falling on the page, not as a halo
 * around the text, and it never competes with the numbers.
 */
@Composable
fun WrappedBackdrop(
    modifier: Modifier = Modifier,
    coverUrl: String? = null,
    topBiased: Boolean = true,
    content: @Composable () -> Unit = {},
) {
    val bloom = remember { Animatable(0f) }
    LaunchedEffect(coverUrl) {
        bloom.snapTo(0f)
        bloom.animateTo(1f, tween(durationMillis = 900, easing = FastOutSlowInEasing))
    }

    Box(modifier = modifier.fillMaxSize()) {
        Canvas(Modifier.fillMaxSize()) {
            drawRect(Color.Black)
            drawWash(alpha = bloom.value * 0.10f, topBiased = topBiased)
        }

        if (coverUrl != null) {
            AsyncImage(
                model =
                    ImageRequest
                        .Builder(LocalContext.current)
                        .data(coverUrl)
                        .crossfade(true)
                        .build(),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier =
                    Modifier
                        .fillMaxSize()
                        .graphicsLayer { alpha = bloom.value * 0.22f },
            )
            Canvas(Modifier.fillMaxSize()) {
                drawRect(
                    brush =
                        Brush.verticalGradient(
                            0f to Color.Black.copy(alpha = 0.55f),
                            0.45f to Color.Black.copy(alpha = 0.75f),
                            1f to Color.Black,
                        ),
                )
            }
        }

        content()
    }
}

/**
 * The only decoration a page gets: a crimson wash falling off towards the opposite edge. Keeping
 * it linear (instead of a radial bloom) is what stops the page from reading as a glowing poster.
 */
private fun DrawScope.drawWash(
    alpha: Float,
    topBiased: Boolean,
) {
    if (alpha <= 0f) return
    val colors =
        listOf(
            WrappedStyle.Accent.copy(alpha = alpha),
            WrappedStyle.Accent.copy(alpha = alpha * 0.35f),
            Color.Transparent,
        )
    drawRect(
        brush =
            if (topBiased) {
                Brush.verticalGradient(colors)
            } else {
                Brush.verticalGradient(colors.reversed())
            },
    )
}
