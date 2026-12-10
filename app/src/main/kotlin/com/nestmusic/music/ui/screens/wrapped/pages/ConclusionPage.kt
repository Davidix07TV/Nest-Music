/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.WrappedConstants
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage

@Composable
fun ConclusionPage(
    isVisible: Boolean,
    onClose: () -> Unit,
) {
    WrappedBackdrop(topBiased = true) {
        WrappedPage(
            eyebrow = stringResource(R.string.wrapped_eyebrow_end),
            visible = isVisible,
        ) {
            Spacer(Modifier.height(28.dp))

            Reveal(visible = isVisible, delayMillis = 60) {
                Icon(
                    painter = painterResource(R.drawable.nest_logo_mark),
                    contentDescription = stringResource(R.string.wrapped_logo_content_description),
                    tint = WrappedStyle.Ink,
                    modifier = Modifier.size(44.dp),
                )
            }

            Spacer(Modifier.height(24.dp))

            Reveal(visible = isVisible, delayMillis = 140) {
                Text(
                    text = stringResource(R.string.wrapped_thank_you),
                    style = WrappedStyle.title().copy(fontSize = 28.sp),
                    textAlign = TextAlign.Center,
                )
            }

            Spacer(Modifier.height(10.dp))

            Reveal(visible = isVisible, delayMillis = 200) {
                Text(
                    text = stringResource(R.string.wrapped_special_thanks),
                    style = WrappedStyle.caption().copy(textAlign = TextAlign.Center),
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            Spacer(Modifier.height(12.dp))

            Reveal(visible = isVisible, delayMillis = 250) {
                Text(
                    text = stringResource(R.string.wrapped_recap_hint, WrappedConstants.YEAR.toString()),
                    style = WrappedStyle.caption().copy(textAlign = TextAlign.Center, fontSize = 12.sp),
                )
            }

            Spacer(Modifier.height(34.dp))

            Reveal(visible = isVisible, delayMillis = 320) {
                WrappedPrimaryButton(
                    label = stringResource(R.string.wrapped_close),
                    onClick = onClose,
                )
            }
        }
    }
}
