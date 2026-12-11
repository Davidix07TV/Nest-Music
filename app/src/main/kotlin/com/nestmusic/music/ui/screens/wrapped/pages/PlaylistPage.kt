/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.LocalWrappedManager
import com.nestmusic.music.ui.screens.wrapped.PlaylistCreationState
import com.nestmusic.music.ui.screens.wrapped.WrappedConstants
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage
import kotlin.random.Random

/**
 * Playlist slide: the year's cover, its name and one action. The action turns into the saved
 * state in place, so the page never shows two buttons for the same thing.
 */
@Composable
fun PlaylistPage(isVisible: Boolean) {
    val manager = LocalWrappedManager.current
    val state by manager.state.collectAsStateWithLifecycle()
    val creation = state.playlistCreationState

    // Each Wrapped year has its own playlist covers; when we run out of prepared artworks the
    // playlist is created without a thumbnail.
    val playlistImageRes =
        remember {
            WrappedConstants.playlistCovers(WrappedConstants.YEAR)?.let { covers ->
                if (Random.nextBoolean()) covers.first else covers.second
            }
        }

    WrappedBackdrop(topBiased = false) {
        WrappedPage(
            eyebrow = stringResource(R.string.wrapped_eyebrow_playlist),
            visible = isVisible,
        ) {
            Spacer(Modifier.height(26.dp))

            if (playlistImageRes != null) {
                Reveal(visible = isVisible, delayMillis = 80) {
                    Image(
                        painter = painterResource(playlistImageRes),
                        contentDescription = stringResource(R.string.wrapped_playlist_cover_desc),
                        modifier =
                            Modifier
                                .size(196.dp)
                                .clip(RoundedCornerShape(20.dp)),
                    )
                }
                Spacer(Modifier.height(24.dp))
            }

            Reveal(visible = isVisible, delayMillis = 160) {
                Text(
                    text = stringResource(R.string.wrapped_playlist_title, WrappedConstants.YEAR.toString()),
                    style = WrappedStyle.title().copy(fontSize = 24.sp),
                    textAlign = TextAlign.Center,
                )
            }

            Spacer(Modifier.height(10.dp))

            Reveal(visible = isVisible, delayMillis = 220) {
                Text(
                    text = stringResource(R.string.wrapped_playlist_hint),
                    style = WrappedStyle.body().copy(textAlign = TextAlign.Center, fontSize = 14.sp),
                )
            }

            Spacer(Modifier.height(30.dp))

            Reveal(visible = isVisible, delayMillis = 300) {
                PlaylistAction(
                    creation = creation,
                    onCreate = {
                        if (creation == PlaylistCreationState.Idle) {
                            manager.createPlaylist(playlistImageRes)
                        }
                    },
                )
            }
        }
    }
}

@Composable
private fun PlaylistAction(
    creation: PlaylistCreationState,
    onCreate: () -> Unit,
) {
    val saved = creation == PlaylistCreationState.Success
    val creating = creation == PlaylistCreationState.Creating

    Row(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(52.dp)
                .clip(CircleShape)
                .background(if (saved) WrappedStyle.SurfaceRaised else WrappedStyle.Ink)
                .clickable(
                    enabled = creation == PlaylistCreationState.Idle,
                    role = Role.Button,
                    onClick = onCreate,
                ),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        when {
            creating -> {
                CircularProgressIndicator(
                    modifier = Modifier.size(16.dp),
                    strokeWidth = 2.dp,
                    color = Color(0xFF0A0A0B),
                )
                Spacer(Modifier.size(10.dp))
            }
            else -> Unit
        }
        Text(
            text =
                stringResource(
                    when {
                        saved -> R.string.wrapped_playlist_saved
                        creating -> R.string.wrapped_playlist_saving
                        else -> R.string.wrapped_create_playlist
                    },
                ),
            style =
                WrappedStyle.body().copy(
                    color = if (saved) WrappedStyle.InkMuted else Color(0xFF0A0A0B),
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 15.sp,
                ),
        )
    }
}
