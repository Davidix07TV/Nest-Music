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
import androidx.compose.ui.geometry.Offset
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
 * The page backdrop used by every Wrapped slide: OLED black, one crimson bloom and, when a
 * cover is available, the cover itself blurred far behind the content so each slide is tinted
 * by the music it talks about. The cover never competes with the text: it sits under a heavy
 * black scrim.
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
            drawBloom(alpha = bloom.value * 0.18f, topBiased = topBiased)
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

/** One off-centre radial bloom: the only decorative element a page gets. */
private fun DrawScope.drawBloom(
    alpha: Float,
    topBiased: Boolean,
) {
    if (alpha <= 0f) return
    val center =
        if (topBiased) {
            Offset(size.width * 0.18f, size.height * 0.12f)
        } else {
            Offset(size.width * 0.86f, size.height * 0.88f)
        }
    val radius = size.minDimension * 1.1f
    drawCircle(
        brush =
            Brush.radialGradient(
                colors = listOf(WrappedStyle.Accent.copy(alpha = alpha), Color.Transparent),
                center = center,
                radius = radius,
            ),
        radius = radius,
        center = center,
    )
}
