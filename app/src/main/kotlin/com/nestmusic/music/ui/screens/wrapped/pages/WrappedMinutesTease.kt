/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.MessagePair
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage

/**
 * Short transitional slide that sets up the minutes reveal. It used to jump forward on a
 * 3.5 s timer; now the page simply waits like every other one, because the flow belongs to
 * the reader and nothing in Wrapped should move on its own.
 */
@Composable
fun WrappedMinutesTease(
    messagePair: MessagePair?,
    isDataReady: Boolean,
) {
    WrappedBackdrop(topBiased = true) {
        WrappedPage(eyebrow = stringResource(R.string.wrapped_eyebrow_minutes)) {
            Spacer(Modifier.height(24.dp))
            Reveal(visible = messagePair != null && isDataReady) {
                Text(
                    text = messagePair?.let { stringResource(it.teaseRes) }.orEmpty(),
                    style = WrappedStyle.title().copy(fontSize = 29.sp),
                    textAlign = TextAlign.Center,
                )
            }

            Spacer(Modifier.height(20.dp))

            Reveal(visible = messagePair != null && isDataReady, delayMillis = 120) {
                Text(
                    text = stringResource(R.string.wrapped_swipe_hint),
                    style = WrappedStyle.caption().copy(fontSize = 12.sp, textAlign = TextAlign.Center),
                )
            }
        }
    }
}
