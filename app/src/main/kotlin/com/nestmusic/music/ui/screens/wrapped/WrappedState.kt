/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

import com.nestmusic.innertube.models.AccountInfo
import com.nestmusic.music.db.entities.Album
import com.nestmusic.music.db.entities.Artist
import com.nestmusic.music.db.entities.SongWithStats

/**
 * What the Wrapped flow is doing right now.
 *
 * [isDataReady] is kept for the callers that already wait on it (Home card, HomeViewModel), but on
 * its own it cannot tell "still counting" from "the query failed", which is why a failed run would
 * previously leave the reader on a page of zeroes. The explicit status is what the screen uses.
 */
enum class WrappedDataStatus {
    /** Nothing asked yet. */
    Idle,

    /** The year is being counted; pages show their loading affordance. */
    Preparing,

    /** The year is loaded — even if some lists came back empty, the numbers are real. */
    Ready,

    /** The query threw; the reader gets a retry instead of a page full of zeros. */
    Failed,
}

data class WrappedState(
    val accountInfo: AccountInfo? = null,
    val totalMinutes: Long = 0,
    val topSongs: List<SongWithStats> = emptyList(),
    val topArtists: List<Artist> = emptyList(),
    val top5Albums: List<Album> = emptyList(),
    val topAlbum: Album? = null,
    val uniqueSongCount: Int = 0,
    val uniqueArtistCount: Int = 0,
    val totalAlbums: Int = 0,
    val status: WrappedDataStatus = WrappedDataStatus.Idle,
    val isDataReady: Boolean = false,
    val trackMap: Map<WrappedScreenType, String?> = emptyMap(),
    val playlistCreationState: PlaylistCreationState = PlaylistCreationState.Idle
)

/** How a data slide should render for a given [WrappedDataStatus]. */
enum class WrappedPageMode {
    /** Show the real numbers. */
    Content,

    /** The year is still being counted. */
    Loading,

    /** Counting failed; offer a retry. */
    Error,
}

/**
 * Single source of truth for the loading/failure gate, kept out of the composable so it can be
 * tested without a device: every slide except the intro depends on the year being counted, and
 * none of them may silently render zeros while it is not.
 */
fun wrappedPageMode(status: WrappedDataStatus): WrappedPageMode =
    when (status) {
        WrappedDataStatus.Ready -> WrappedPageMode.Content
        WrappedDataStatus.Failed -> WrappedPageMode.Error
        WrappedDataStatus.Idle, WrappedDataStatus.Preparing -> WrappedPageMode.Loading
    }
