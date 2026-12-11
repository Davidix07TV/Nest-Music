/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp

/**
 * Layout rhythm for the Nest UI.
 *
 * Every screen shares one horizontal gutter and one section rhythm so the app feels drawn by a
 * single hand: content never touches the edge, sections breathe by the same amount, and list rows
 * and covers use the same corner family. Screens must use these values instead of local numbers;
 * that is what keeps density consistent between Home, Library, Playlist and Settings.
 */
object NestSpacing {
    /** Screen gutter for content that is not a full-bleed list. */
    val gutter = 20.dp

    /** Gap between a section title and the content under it. */
    val titleToContent = 10.dp

    /** Vertical gap between two sections. */
    val sectionGap = 28.dp

    /** Gap between two rows inside one group (settings groups, queue). */
    val rowGap = 2.dp

    /** Height of a two-line list row. */
    val listRowHeight = 64.dp

    /** Size of the leading cover in a list row. */
    val listCover = 48.dp
}

/**
 * Corner scale for the Nest UI.
 *
 * The app has one corner language: covers are 12dp tiles, rows and cards 16dp, sheets 28dp.
 * Corners stay modest on purpose — large radii on every surface are what makes an interface read
 * as generic. Smaller radii scale down instead of becoming square, because Nest has no square
 * corners.
 */
object NestCorners {
    val cover = 12.dp
    val row = 16.dp
    val card = 18.dp
    val sheet = 28.dp

    @Composable
    fun coverShape(): RoundedCornerShape = RoundedCornerShape(cover)

    @Composable
    fun rowShape(): RoundedCornerShape = RoundedCornerShape(row)

    @Composable
    fun cardShape(): RoundedCornerShape = RoundedCornerShape(card)

    @Composable
    fun sheetShape(): RoundedCornerShape = RoundedCornerShape(sheet)
}
