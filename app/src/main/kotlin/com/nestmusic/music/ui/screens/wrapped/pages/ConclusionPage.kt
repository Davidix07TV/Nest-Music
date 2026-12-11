/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.LocalWrappedManager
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
    val manager = LocalWrappedManager.current
    val state by manager.state.collectAsStateWithLifecycle()
    val context = LocalContext.current

    // Sharing sends the numbers that are already on screen — nothing is recomputed and nothing
    // is invented: when the year has no top song the sentence says so instead of picking one.
    val shareText =
        stringResource(
            R.string.wrapped_share_text,
            WrappedConstants.YEAR.toString(),
            state.totalMinutes,
            state.uniqueSongCount,
            state.uniqueArtistCount,
            state.topSongs.firstOrNull()?.title ?: stringResource(R.string.wrapped_share_empty_song),
        )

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
                WrappedShareButton(
                    onClick = {
                        val intent =
                            Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, shareText)
                            }
                        context.startActivity(
                            Intent.createChooser(intent, context.getString(R.string.wrapped_share_chooser)),
                        )
                    },
                )
            }

            Spacer(Modifier.height(10.dp))

            Reveal(visible = isVisible, delayMillis = 400) {
                WrappedPrimaryButton(
                    label = stringResource(R.string.wrapped_close),
                    onClick = onClose,
                )
            }
        }
    }
}

/**
 * Secondary action of the last slide: the same pill silhouette as the primary button, outline only,
 * so the flow keeps exactly one filled action per page.
 */
@Composable
private fun WrappedShareButton(onClick: () -> Unit) {
    Row(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(52.dp)
                .clip(CircleShape)
                .background(WrappedStyle.SurfaceRaised)
                .clickable(role = Role.Button, onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        // The label already names the action; the icon stays decorative so the button is not
        // announced twice by a screen reader.
        Icon(
            painter = painterResource(R.drawable.share),
            contentDescription = null,
            tint = WrappedStyle.Ink,
            modifier = Modifier.size(18.dp),
        )
        Spacer(Modifier.size(10.dp))
        Text(
            text = stringResource(R.string.wrapped_share_summary),
            style =
                WrappedStyle.body().copy(
                    color = WrappedStyle.Ink,
                    fontSize = 15.sp,
                ),
        )
    }
}
