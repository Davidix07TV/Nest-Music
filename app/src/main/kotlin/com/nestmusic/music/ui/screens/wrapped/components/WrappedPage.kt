/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import coil3.request.ImageRequest
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle

/**
 * Shared page shell: a small uppercase eyebrow, then the body of the slide. Every slide starts
 * from here so spacing, alignment and reveal timing stay identical.
 */
@Composable
fun WrappedPage(
    eyebrow: String,
    modifier: Modifier = Modifier,
    visible: Boolean = true,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(
        modifier =
            modifier
                .fillMaxSize()
                .padding(
                    horizontal = WrappedStyle.PageHorizontalPadding,
                    vertical = WrappedStyle.PageVerticalPadding,
                ),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Reveal(visible = visible, delayMillis = 0) {
            Text(text = eyebrow.uppercase(), style = WrappedStyle.eyebrow())
        }

        content()
    }
}

/** Fade + short slide up, staggered by [delayMillis]. Used for every piece of a page. */
@Composable
fun Reveal(
    visible: Boolean,
    delayMillis: Int = 0,
    content: @Composable () -> Unit,
) {
    AnimatedVisibility(
        visible = visible,
        enter =
            fadeIn(tween(durationMillis = 520, delayMillis = delayMillis)) +
                slideInVertically(
                    animationSpec =
                        tween(
                            durationMillis = 520,
                            delayMillis = delayMillis,
                            easing = FastOutSlowInEasing,
                        ),
                    initialOffsetY = { it / 6 },
                ),
    ) {
        content()
    }
}

/** Hairline rule: the only separator a Wrapped page needs. */
@Composable
fun WrappedHairline(modifier: Modifier = Modifier) {
    Spacer(
        modifier =
            modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(WrappedStyle.Hairline),
    )
}

/**
 * The big number of a slide. It counts up once the page becomes visible and shrinks only as
 * far as it must to stay on one line.
 */
@Composable
fun WrappedCountUp(
    value: Long,
    visible: Boolean,
    modifier: Modifier = Modifier,
    suffix: String? = null,
) {
    val animated = remember { Animatable(0f) }
    LaunchedEffect(visible, value) {
        if (visible && value > 0) {
            animated.animateTo(
                targetValue = value.toFloat(),
                animationSpec = tween(durationMillis = 1400, easing = FastOutSlowInEasing),
            )
        }
    }

    val baseStyle = WrappedStyle.displayNumber().copy(fontSize = WrappedStyle.NumberMaxSize)

    BoxWithConstraints(modifier = modifier.fillMaxWidth()) {
        val measurer = rememberTextMeasurer()
        val text = formatWrappedNumber(animated.value.toLong())
        val availableWidth = constraints.maxWidth
        // Shrink only as far as needed so long counts still fit on a single line.
        val numberStyle =
            remember(text, availableWidth, baseStyle) {
                var style = baseStyle
                while (
                    style.fontSize.value > WrappedStyle.NumberMinSize.value &&
                    measurer.measure(text, style).size.width > availableWidth
                ) {
                    style = style.copy(fontSize = style.fontSize * 0.94f)
                }
                style
            }

        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Bottom,
            horizontalArrangement = Arrangement.Center,
        ) {
            Text(
                text = text,
                style = numberStyle,
                maxLines = 1,
                textAlign = TextAlign.Center,
            )
            if (suffix != null) {
                Text(
                    text = suffix,
                    style = WrappedStyle.caption().copy(fontSize = 13.sp),
                    modifier = Modifier.padding(start = 6.dp, bottom = 12.dp),
                )
            }
        }
    }
}

/** A framed cover, rounded like every other cover in the app; a quiet mark when there is none. */
@Composable
fun WrappedCover(
    url: String?,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    size: Dp = 168.dp,
    shape: Shape = RoundedCornerShape(20.dp),
) {
    Box(
        modifier =
            modifier
                .size(size)
                .clip(shape)
                .background(WrappedStyle.SurfaceRaised)
                .border(1.dp, WrappedStyle.Hairline, shape),
        contentAlignment = Alignment.Center,
    ) {
        if (url.isNullOrBlank()) {
            Canvas(Modifier.fillMaxSize()) {
                drawCircle(
                    color = WrappedStyle.InkFaint,
                    radius = this.size.minDimension * 0.12f,
                    center = Offset(this.size.width / 2f, this.size.height / 2f),
                    style = Stroke(width = 2f),
                )
            }
        } else {
            AsyncImage(
                model =
                    ImageRequest
                        .Builder(LocalContext.current)
                        .data(url)
                        .build(),
                contentDescription = contentDescription,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
        }
    }
}

/**
 * A ranked row in a top-five list: index, cover, title and a supporting line, closed by a
 * hairline by the caller. No cards: the list reads like a credits page.
 */
@Composable
fun WrappedRankRow(
    rank: Int,
    title: String,
    subtitle: String,
    coverUrl: String?,
    modifier: Modifier = Modifier,
    roundCover: Boolean = false,
    contentDescription: String? = null,
) {
    Row(
        modifier =
            modifier
                .fillMaxWidth()
                .heightIn(min = 64.dp)
                .padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = rank.toString().padStart(2, '0'),
            style = WrappedStyle.caption().copy(fontSize = 12.sp),
            modifier = Modifier.width(28.dp),
        )
        Box(
            modifier =
                Modifier
                    .padding(end = 14.dp)
                    .size(44.dp)
                    .clip(if (roundCover) CircleShape else RoundedCornerShape(10.dp))
                    .background(WrappedStyle.SurfaceRaised),
        ) {
            if (!coverUrl.isNullOrBlank()) {
                AsyncImage(
                    model =
                        ImageRequest
                            .Builder(LocalContext.current)
                            .data(coverUrl)
                            .build(),
                    contentDescription = contentDescription ?: title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            }
        }
        Column(Modifier.weight(1f)) {
            Text(
                text = title,
                style = WrappedStyle.body().copy(color = WrappedStyle.Ink, fontSize = 15.sp),
                maxLines = 1,
            )
            Text(
                text = subtitle,
                style = WrappedStyle.caption(),
                maxLines = 1,
            )
        }
    }
}

/** Localised grouping is the caller's job; this only keeps the digits after the count-up. */
internal fun formatWrappedNumber(value: Long): String = value.coerceAtLeast(0).toString()
