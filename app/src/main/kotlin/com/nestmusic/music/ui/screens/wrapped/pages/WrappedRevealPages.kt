/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.db.entities.Album
import com.nestmusic.music.db.entities.Artist
import com.nestmusic.music.db.entities.SongWithStats
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedCover
import com.nestmusic.music.ui.screens.wrapped.components.WrappedHairline
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage

/**
 * "Your number one" slides: cover, title, one supporting line. The cover tints the backdrop,
 * so the page feels built around that specific track/album/artist without extra decoration.
 */
@Composable
private fun WrappedRevealPage(
    eyebrow: String,
    title: String?,
    subtitle: String,
    coverUrl: String?,
    coverDescription: String,
    isVisible: Boolean,
    circleCover: Boolean = false,
) {
    WrappedBackdrop(coverUrl = coverUrl, topBiased = true) {
        WrappedPage(eyebrow = eyebrow, visible = isVisible) {
            Spacer(Modifier.height(28.dp))

            Reveal(visible = isVisible, delayMillis = 80) {
                WrappedCover(
                    url = coverUrl,
                    contentDescription = coverDescription,
                    shape = if (circleCover) CircleShape else RoundedCornerShape(20.dp),
                )
            }

            Spacer(Modifier.height(26.dp))

            Reveal(visible = isVisible, delayMillis = 170) {
                Text(
                    text = title ?: stringResource(R.string.wrapped_no_data),
                    style = WrappedStyle.title().copy(fontSize = 26.sp, lineHeight = 31.sp),
                    textAlign = TextAlign.Center,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }

            Spacer(Modifier.height(14.dp))

            Reveal(visible = isVisible, delayMillis = 250) {
                WrappedHairline(Modifier.padding(horizontal = 44.dp))
            }

            Spacer(Modifier.height(14.dp))

            Reveal(visible = isVisible, delayMillis = 320) {
                Text(
                    text = subtitle,
                    style = WrappedStyle.body().copy(textAlign = TextAlign.Center, fontSize = 15.sp),
                )
            }
        }
    }
}

@Composable
fun WrappedTopSongScreen(
    topSong: SongWithStats?,
    isVisible: Boolean,
) {
    WrappedRevealPage(
        eyebrow = stringResource(R.string.wrapped_eyebrow_top_song),
        title = topSong?.title,
        subtitle = stringResource(
            R.string.wrapped_top_song_listening_time,
            (topSong?.timeListened ?: 0L) / 60000,
        ),
        coverUrl = topSong?.thumbnailUrl,
        coverDescription = stringResource(R.string.wrapped_top_song_album_art_content_description),
        isVisible = isVisible,
    )
}

@Composable
fun WrappedTopAlbumScreen(
    topAlbum: Album?,
    isVisible: Boolean,
) {
    WrappedRevealPage(
        eyebrow = stringResource(R.string.wrapped_eyebrow_top_album),
        title = topAlbum?.title,
        subtitle = stringResource(
            R.string.wrapped_album_listening_time,
            (topAlbum?.timeListened ?: 0L) / 60000,
        ),
        coverUrl = topAlbum?.thumbnailUrl,
        coverDescription = stringResource(R.string.album_art_for, topAlbum?.title.orEmpty()),
        isVisible = isVisible,
    )
}

@Composable
fun WrappedTopArtistScreen(
    topArtist: Artist?,
    isVisible: Boolean,
) {
    WrappedRevealPage(
        eyebrow = stringResource(R.string.wrapped_eyebrow_top_artist),
        title = topArtist?.title,
        subtitle = stringResource(
            R.string.wrapped_top_artist_listening_time,
            (topArtist?.timeListened ?: 0) / 60000,
        ),
        coverUrl = topArtist?.thumbnailUrl,
        coverDescription = stringResource(R.string.wrapped_top_artist_image_content_description),
        isVisible = isVisible,
        circleCover = true,
    )
}
