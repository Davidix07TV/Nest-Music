/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped.pages

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.db.entities.Album
import com.nestmusic.music.db.entities.Artist
import com.nestmusic.music.db.entities.SongWithStats
import com.nestmusic.music.ui.screens.wrapped.WrappedStyle
import com.nestmusic.music.ui.screens.wrapped.components.Reveal
import com.nestmusic.music.ui.screens.wrapped.components.WrappedBackdrop
import com.nestmusic.music.ui.screens.wrapped.components.WrappedHairline
import com.nestmusic.music.ui.screens.wrapped.components.WrappedPage
import com.nestmusic.music.ui.screens.wrapped.components.WrappedRankRow

/**
 * The three "top five" slides share one list: rank, cover, title, supporting line, separated
 * by hairlines. Each row keeps its own data source, the layout does not.
 */
@Composable
private fun WrappedTopListPage(
    eyebrowRes: Int,
    captionRes: Int,
    size: Int,
    isVisible: Boolean,
    emptyRes: Int,
    row: @Composable (index: Int) -> Unit,
    topBiased: Boolean,
) {
    WrappedBackdrop(topBiased = topBiased) {
        WrappedPage(
            eyebrow = stringResource(eyebrowRes),
            visible = isVisible,
        ) {
            Spacer(Modifier.height(22.dp))

            if (size == 0) {
                // A year with too few plays still has a page here. It says so once, in the same
                // type as the copy, instead of showing five empty rows.
                Reveal(visible = isVisible, delayMillis = 90) {
                    Text(
                        text = stringResource(emptyRes),
                        style = WrappedStyle.body().copy(textAlign = TextAlign.Center),
                        modifier = Modifier.padding(horizontal = 12.dp),
                    )
                }
                Spacer(Modifier.height(22.dp))
                Reveal(visible = isVisible, delayMillis = 160) {
                    Text(
                        text = stringResource(captionRes),
                        style = WrappedStyle.caption().copy(textAlign = TextAlign.Center, fontSize = 12.sp),
                        modifier = Modifier.padding(horizontal = 8.dp),
                    )
                }
                return@WrappedPage
            }

            Column(
                modifier =
                    Modifier
                        .weight(1f, fill = false)
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState()),
            ) {
                repeat(size) { index ->
                    Reveal(visible = isVisible, delayMillis = 90 + index * 70) {
                        Column {
                            if (index == 0) WrappedHairline()
                            row(index)
                            WrappedHairline()
                        }
                    }
                }
            }

            Spacer(Modifier.height(18.dp))

            Reveal(visible = isVisible, delayMillis = 90 + size * 70) {
                Text(
                    text = stringResource(captionRes),
                    style = WrappedStyle.caption().copy(textAlign = TextAlign.Center, fontSize = 12.sp),
                    modifier = Modifier.padding(horizontal = 8.dp),
                )
            }
        }
    }
}

@Composable
fun WrappedTop5SongsScreen(
    topSongs: List<SongWithStats>,
    isVisible: Boolean,
) {
    WrappedTopListPage(
        eyebrowRes = R.string.wrapped_eyebrow_top5_songs,
        captionRes = R.string.wrapped_top_5_songs_caption,
        emptyRes = R.string.wrapped_empty_top_songs,
        size = topSongs.size.coerceAtMost(5),
        isVisible = isVisible,
        topBiased = false,
    ) { index ->
        val song = topSongs[index]
        // Resolved here, not inside the join: stringResource is @Composable.
        val andLabel = stringResource(R.string.and)
        WrappedRankRow(
            rank = index + 1,
            title = song.title,
            subtitle =
                song.artists
                    .joinToString(" $andLabel ") { it.name }
                    .ifBlank { song.artistName.orEmpty() },
            coverUrl = song.thumbnailUrl,
        )
    }
}

@Composable
fun WrappedTop5AlbumsScreen(
    topAlbums: List<Album>,
    isVisible: Boolean,
) {
    WrappedTopListPage(
        eyebrowRes = R.string.wrapped_eyebrow_top5_albums,
        captionRes = R.string.wrapped_top_5_albums_caption,
        emptyRes = R.string.wrapped_empty_top_albums,
        size = topAlbums.size.coerceAtMost(5),
        isVisible = isVisible,
        topBiased = true,
    ) { index ->
        val album = topAlbums[index]
        WrappedRankRow(
            rank = index + 1,
            title = album.title,
            subtitle = stringResource(
                R.string.wrapped_album_listening_time_minutes,
                (album.timeListened ?: 0L) / 60000,
            ),
            coverUrl = album.thumbnailUrl,
            contentDescription = stringResource(R.string.album_art_for, album.title),
        )
    }
}

@Composable
fun WrappedTop5ArtistsScreen(
    topArtists: List<Artist>,
    isVisible: Boolean,
) {
    WrappedTopListPage(
        eyebrowRes = R.string.wrapped_eyebrow_top5_artists,
        captionRes = R.string.wrapped_top_5_artists_caption,
        emptyRes = R.string.wrapped_empty_top_artists,
        size = topArtists.size.coerceAtMost(5),
        isVisible = isVisible,
        topBiased = false,
    ) { index ->
        val artist = topArtists[index]
        WrappedRankRow(
            rank = index + 1,
            title = artist.title,
            subtitle = stringResource(
                R.string.wrapped_artist_listening_time,
                (artist.timeListened ?: 0) / 60000,
            ),
            coverUrl = artist.thumbnailUrl,
            roundCover = true,
            contentDescription = stringResource(R.string.wrapped_top_artist_image_content_description),
        )
    }
}
