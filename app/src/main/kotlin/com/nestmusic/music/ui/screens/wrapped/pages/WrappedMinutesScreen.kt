/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.MessagePair
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedCountUp
import com.nestmusic.music.ui.screens.wrapped.components.WrappedHairline
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage

@Composable
fun WrappedMinutesScreen(
    messagePair: MessagePair?,
    totalMinutes: Long,
    isVisible: Boolean,
) {
    WrappedBackdrop(topBiased = true) {
        WrappedPage(
            eyebrow = stringResource(R.string.wrapped_eyebrow_minutes),
            visible = isVisible,
        ) {
            Spacer(Modifier.height(26.dp))

            Reveal(visible = isVisible, delayMillis = 90) {
                WrappedCountUp(
                    value = totalMinutes,
                    visible = isVisible,
                    suffix = stringResource(R.string.wrapped_unit_minutes),
                )
            }

            Spacer(Modifier.height(18.dp))

            Reveal(visible = isVisible, delayMillis = 180) {
                WrappedHairline(Modifier.padding(horizontal = 32.dp))
            }

            Spacer(Modifier.height(18.dp))

            Reveal(visible = isVisible, delayMillis = 260) {
                FormattedText(
                    text = messagePair?.let { stringResource(it.revealRes, totalMinutes) }.orEmpty(),
                    modifier = Modifier.padding(horizontal = 8.dp),
                    style = WrappedStyle.body().copy(textAlign = TextAlign.Center),
                )
            }
        }
    }
}

/**
 * Renders the `**…**` emphasis used by the Wrapped copy: the highlight becomes a heavier,
 * brighter run of text instead of a markdown artefact.
 */
@Composable
fun FormattedText(
    text: String,
    modifier: Modifier = Modifier,
    style: TextStyle,
) {
    val annotatedString =
        buildAnnotatedString {
            // The copy marks emphasis with **…**; alternate plain/emphasis runs instead of
            // leaving the asterisks on screen.
            text.split("**").forEachIndexed { index, part ->
                if (index % 2 == 0) {
                    append(part)
                } else {
                    withStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = WrappedStyle.Ink)) {
                        append(part)
                    }
                }
            }
        }
    Text(text = annotatedString, modifier = modifier, style = style)
}
