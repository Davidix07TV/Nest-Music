/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBarDefaults
import androidx.compose.material3.SheetState
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.surfaceColorAtElevation
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.unit.dp
import com.nestmusic.music.ui.theme.LocalAppleMusicAppearance
import com.nestmusic.music.ui.theme.PlayerAppearance

val LocalBottomSheetPageState = compositionLocalOf { BottomSheetPageState() }

@Stable
class BottomSheetPageState(
    isVisible: Boolean = false,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    private var hostVisible by mutableStateOf(isVisible)
    private var sheetContent by mutableStateOf(content)
    private var owner: BottomSheetPageState? = null
    private var launchAppearance: PlayerAppearance? = null

    internal var appearance: PlayerAppearance? by mutableStateOf(null)
        private set

    var isVisible: Boolean
        get() = owner?.isVisible ?: hostVisible
        set(value) { owner?.let { it.isVisible = value } ?: run { hostVisible = value } }

    var content: @Composable ColumnScope.() -> Unit
        get() = owner?.content ?: sheetContent
        set(value) { owner?.let { it.content = value } ?: run { sheetContent = value } }

    // A scoped handle forwards to the same host: no second sheet, navigation or playback state.
    internal fun scopedTo(appearance: PlayerAppearance): BottomSheetPageState = BottomSheetPageState().also {
        it.owner = owner ?: this
        it.launchAppearance = appearance
    }

    fun show(content: @Composable ColumnScope.() -> Unit) {
        val target = owner ?: this
        target.appearance = launchAppearance
        target.content = content
        target.isVisible = true
    }

    fun dismiss() {
        isVisible = false
        // Retain the appearance through the closing animation. A subsequent unscoped show resets it.
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BottomSheetPage(
    modifier: Modifier = Modifier,
    state: BottomSheetPageState,
    background: Color = Color.Unspecified,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false)
    val openedWithAppearance = state.appearance
    // Keep the Apple origin, but follow live dark/pure-black/accent changes while the sheet is open.
    val appearance = if (openedWithAppearance != null) {
        LocalAppleMusicAppearance.current ?: openedWithAppearance
    } else null
    PlayerAppearanceTheme(appearance) {
        BottomSheetPageContent(
            modifier = modifier,
            state = state,
            sheetState = sheetState,
            background = if (background == Color.Unspecified) MaterialTheme.colorScheme.surfaceColorAtElevation(NavigationBarDefaults.Elevation) else background,
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BottomSheetPageContent(
    modifier: Modifier = Modifier,
    state: BottomSheetPageState,
    sheetState: SheetState,
    background: Color = MaterialTheme.colorScheme.surfaceColorAtElevation(NavigationBarDefaults.Elevation),
) {
    val focusManager = LocalFocusManager.current

    AnimatedBottomSheet(
        isVisible = state.isVisible,
        onDismissRequest = {
            focusManager.clearFocus()
            state.isVisible = false
        },
        sheetState = sheetState,
        containerColor = background,
        contentColor = MaterialTheme.colorScheme.onSurface,
        dragHandle = {
            Box(
                modifier = Modifier
                    .padding(vertical = 12.dp)
                    .size(width = 32.dp, height = 4.dp)
                    .clip(RoundedCornerShape(2.dp))
                    .background(MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f))
            )
        },
        modifier = modifier.fillMaxHeight()
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(bottom = 16.dp)
        ) {
            state.content(this)
        }
    }
}
