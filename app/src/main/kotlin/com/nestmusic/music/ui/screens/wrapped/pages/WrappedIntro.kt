/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.WrappedConstants
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import kotlinx.coroutines.delay

/**
 * Opening slide: the year, the brand mark and one line of copy. The year sits in the page
 * like a poster credit instead of a rotating outlined watermark.
 */
@Composable
fun WrappedIntro(
    isDataReady: Boolean,
    onNext: () -> Unit,
) {
    var visible by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        delay(120)
        visible = true
    }

    WrappedBackdrop(topBiased = true) {
        Column(
            modifier =
                Modifier
                    .fillMaxSize()
                    .padding(
                        horizontal = WrappedStyle.PageHorizontalPadding,
                        vertical = WrappedStyle.PageVerticalPadding,
                    ),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Box(
                modifier =
                    Modifier
                        .size(220.dp)
                        .clip(CircleShape)
                        .background(
                            Brush.radialGradient(
                                colors = listOf(WrappedStyle.Accent.copy(alpha = 0.22f), Color.Transparent),
                            ),
                        ),
                contentAlignment = Alignment.Center,
            ) {
                Reveal(visible = visible, delayMillis = 0) {
                    Text(
                        text = WrappedConstants.YEAR.toString(),
                        style = WrappedStyle.displayNumber().copy(fontSize = 96.sp, letterSpacing = (-3.5).sp),
                    )
                }
            }

            Spacer(Modifier.height(8.dp))

            Reveal(visible = visible, delayMillis = 120) {
                Text(
                    text = stringResource(R.string.wrapped_intro_brand),
                    style = WrappedStyle.eyebrow().copy(letterSpacing = 4.sp),
                )
            }

            Spacer(Modifier.height(14.dp))

            Reveal(visible = visible, delayMillis = 200) {
                Text(
                    text = stringResource(R.string.wrapped_intro_subtitle),
                    style = WrappedStyle.body(),
                    textAlign = TextAlign.Center,
                )
            }

            Spacer(Modifier.height(36.dp))

            Reveal(visible = visible, delayMillis = 280) {
                WrappedPrimaryButton(
                    label = stringResource(R.string.wrapped_intro_button),
                    // Never a dead end: the pages fill in as the year is computed, so the
                    // reader can move on straight away.
                    loading = !isDataReady,
                    onClick = onNext,
                )
            }

            Spacer(Modifier.height(14.dp))

            Reveal(visible = visible, delayMillis = 360) {
                Text(
                    text = stringResource(R.string.wrapped_swipe_hint),
                    style = WrappedStyle.caption().copy(fontSize = 12.sp),
                    textAlign = TextAlign.Center,
                )
            }
        }
    }
}

/**
 * The only filled button of the flow: a white pill on the black page, matching the app's
 * primary actions. While the year is still being computed it shows a progress ring.
 */
@Composable
internal fun WrappedPrimaryButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    loading: Boolean = false,
) {
    val clickable = enabled

    Row(
        modifier =
            modifier
                .fillMaxWidth()
                .height(52.dp)
                .clip(CircleShape)
                .background(if (clickable) WrappedStyle.Ink else WrappedStyle.SurfaceRaised)
                .clickable(enabled = clickable, role = Role.Button, onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        if (loading) {
            CircularProgressIndicator(
                modifier = Modifier.size(15.dp),
                strokeWidth = 2.dp,
                color = WrappedStyle.InkMuted,
            )
            Spacer(Modifier.size(10.dp))
        }
        Text(
            text = label,
            style =
                WrappedStyle
                    .body()
                    // Ink on paper: the pill is white, so the label has to be black.
                    .copy(
                        color = Color(0xFF0A0A0B),
                        fontSize = 16.sp,
                        fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
                    ),
        )
    }
}
