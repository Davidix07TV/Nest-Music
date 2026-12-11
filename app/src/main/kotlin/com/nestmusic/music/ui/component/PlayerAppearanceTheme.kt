/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import com.nestmusic.music.ui.theme.LocalOriginalPlayerAppearance
import com.nestmusic.music.ui.theme.PlayerAppearance

/**
 * Only player-owned overlays carry the original appearance to the global sheet hosts. Navigation
 * destinations do not inherit it. Scoped handles also carry it to nested sheets opened by a menu.
 */
@Composable
internal fun PlayerAppearanceTheme(
    appearance: PlayerAppearance?,
    content: @Composable () -> Unit,
) {
    if (appearance == null) {
        content()
        return
    }
    val menuState = LocalMenuState.current
    val pageState = LocalBottomSheetPageState.current
    val scopedMenu = remember(menuState, appearance) { menuState.scopedTo(appearance) }
    val scopedPage = remember(pageState, appearance) { pageState.scopedTo(appearance) }
    MaterialTheme(
        colorScheme = appearance.colors,
        typography = appearance.typography,
        shapes = appearance.shapes,
    ) {
        CompositionLocalProvider(
            LocalOriginalPlayerAppearance provides true,
            LocalMenuState provides scopedMenu,
            LocalBottomSheetPageState provides scopedPage,
            content = content,
        )
    }
}
