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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedCountUp
import com.nestmusic.music.ui.screens.wrapped.components.WrappedHairline
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage

/**
 * The three "how much" slides (songs, albums, artists) share one layout: a label, the count
 * and a single supporting line. They used to be three near copies with different type sizes.
 */
@Composable
private fun WrappedTotalPage(
    eyebrowRes: Int,
    subtitleRes: Int,
    count: Long,
    unitRes: Int,
    isVisible: Boolean,
    topBiased: Boolean,
) {
    WrappedBackdrop(topBiased = topBiased) {
        WrappedPage(
            eyebrow = stringResource(eyebrowRes),
            visible = isVisible,
        ) {
            Spacer(Modifier.height(26.dp))

            Reveal(visible = isVisible, delayMillis = 90) {
                WrappedCountUp(
                    value = count,
                    visible = isVisible,
                    suffix = stringResource(unitRes),
                )
            }

            Spacer(Modifier.height(18.dp))

            Reveal(visible = isVisible, delayMillis = 180) {
                WrappedHairline(Modifier.padding(horizontal = 32.dp))
            }

            Spacer(Modifier.height(18.dp))

            Reveal(visible = isVisible, delayMillis = 260) {
                Text(
                    text = stringResource(subtitleRes),
                    style = WrappedStyle.body().copy(textAlign = TextAlign.Center),
                )
            }
        }
    }
}

@Composable
fun WrappedTotalSongsScreen(
    uniqueSongCount: Int,
    isVisible: Boolean,
) {
    WrappedTotalPage(
        eyebrowRes = R.string.wrapped_eyebrow_you_played,
        subtitleRes = R.string.wrapped_total_songs_label,
        count = uniqueSongCount.toLong(),
        unitRes = R.string.wrapped_unit_songs,
        isVisible = isVisible,
        topBiased = false,
    )
}

@Composable
fun WrappedTotalAlbumsScreen(
    uniqueAlbumCount: Int,
    isVisible: Boolean,
) {
    WrappedTotalPage(
        eyebrowRes = R.string.wrapped_eyebrow_you_visited,
        subtitleRes = R.string.wrapped_total_albums_label,
        count = uniqueAlbumCount.toLong(),
        unitRes = R.string.wrapped_unit_albums,
        isVisible = isVisible,
        topBiased = true,
    )
}

@Composable
fun WrappedTotalArtistsScreen(
    uniqueArtistCount: Int,
    isVisible: Boolean,
) {
    WrappedTotalPage(
        eyebrowRes = R.string.wrapped_eyebrow_you_followed,
        subtitleRes = R.string.wrapped_total_artists_label,
        count = uniqueArtistCount.toLong(),
        unitRes = R.string.wrapped_unit_artists,
        isVisible = isVisible,
        topBiased = false,
    )
}
