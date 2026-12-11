/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.components

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedPrimaryButton

/**
 * What a Wrapped page shows while the year is still being counted, or when counting it failed.
 *
 * Wrapped is read one page at a time, so a page must never be silently blank: it either says that
 * the numbers are on their way, or it says that they could not be read and offers the one action
 * that helps. The layout is the same as every other slide — eyebrow, one line, hairline, one
 * action — so an error never looks like a different app.
 */
@Composable
fun WrappedStatusPage(
    eyebrow: String,
    modifier: Modifier = Modifier,
) {
    WrappedPage(eyebrow = eyebrow, modifier = modifier) {
        Spacer(Modifier.height(24.dp))
        Reveal(visible = true) {
            CircularProgressIndicator(
                modifier = Modifier.size(22.dp),
                strokeWidth = 2.dp,
                color = WrappedStyle.InkMuted,
            )
        }
        Spacer(Modifier.height(18.dp))
        Reveal(visible = true, delayMillis = 80) {
            Text(
                text = stringResource(R.string.wrapped_loading_title),
                style = WrappedStyle.title().copy(fontSize = 24.sp),
                textAlign = TextAlign.Center,
            )
        }
        Spacer(Modifier.height(10.dp))
        Reveal(visible = true, delayMillis = 140) {
            Text(
                text = stringResource(R.string.wrapped_loading_hint),
                style = WrappedStyle.caption().copy(textAlign = TextAlign.Center),
                modifier = Modifier.padding(horizontal = 24.dp),
            )
        }
    }
}

/**
 * The failed variant. It reuses the same shell, replaces the spinner with a counted statement of
 * what happened and puts the retry in the flow's only filled button.
 */
@Composable
fun WrappedErrorPage(
    eyebrow: String,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier,
) {
    WrappedPage(eyebrow = eyebrow, modifier = modifier) {
        Spacer(Modifier.height(24.dp))
        Reveal(visible = true) {
            Text(
                text = stringResource(R.string.wrapped_error_title),
                style = WrappedStyle.title().copy(fontSize = 24.sp),
                textAlign = TextAlign.Center,
            )
        }
        Spacer(Modifier.height(10.dp))
        Reveal(visible = true, delayMillis = 80) {
            Text(
                text = stringResource(R.string.wrapped_error_hint),
                style = WrappedStyle.caption().copy(textAlign = TextAlign.Center),
                modifier = Modifier.padding(horizontal = 20.dp),
            )
        }
        Spacer(Modifier.height(28.dp))
        Reveal(visible = true, delayMillis = 160) {
            WrappedPrimaryButton(
                label = stringResource(R.string.wrapped_error_retry),
                onClick = onRetry,
            )
        }
    }
}
