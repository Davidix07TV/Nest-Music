/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.ModalBottomSheetDefaults
import androidx.compose.material3.ModalBottomSheetProperties
import androidx.compose.material3.SheetState
import androidx.compose.material3.contentColorFor
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.nestmusic.music.ui.theme.LocalAppleMusicAppearance
import com.nestmusic.music.ui.theme.LocalOriginalPlayerAppearance
import com.nestmusic.music.ui.theme.NestSunsetBrushHorizontal
import com.nestmusic.music.ui.theme.PlayerAppearance
import com.nestmusic.music.ui.theme.useNestUi

val LocalMenuState = compositionLocalOf { MenuState() }

@Stable
class MenuState(
    isVisible: Boolean = false,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    private var hostVisible by mutableStateOf(isVisible)
    private var sheetContent by mutableStateOf(content)
    private var owner: MenuState? = null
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
    internal fun scopedTo(appearance: PlayerAppearance): MenuState = MenuState().also {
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
fun AnimatedBottomSheet(
    isVisible: Boolean,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    sheetState: SheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false),
    sheetMaxWidth: Dp = BottomSheetDefaults.SheetMaxWidth,
    shape: Shape = BottomSheetDefaults.ExpandedShape,
    containerColor: Color = BottomSheetDefaults.ContainerColor,
    contentColor: Color = contentColorFor(containerColor),
    tonalElevation: Dp = 0.dp,
    scrimColor: Color = BottomSheetDefaults.ScrimColor,
    dragHandle: @Composable (() -> Unit)? = { BottomSheetDefaults.DragHandle() },
    contentWindowInsets: @Composable () -> WindowInsets = { BottomSheetDefaults.modalWindowInsets },
    properties: ModalBottomSheetProperties = ModalBottomSheetDefaults.properties,
    content: @Composable ColumnScope.() -> Unit,
) {
    var lastContent by remember { mutableStateOf(content) }

    LaunchedEffect(content) {
        if (isVisible) {
            lastContent = content
        }
    }

    LaunchedEffect(isVisible) {
        if (isVisible) {
            sheetState.show()
        } else {
            sheetState.hide()
        }
    }

    if (!sheetState.isVisible && !isVisible) {
        return
    }

    ModalBottomSheet(
        onDismissRequest = onDismissRequest,
        modifier = modifier,
        sheetState = sheetState,
        sheetMaxWidth = sheetMaxWidth,
        shape = shape,
        containerColor = containerColor,
        contentColor = contentColor,
        tonalElevation = tonalElevation,
        scrimColor = scrimColor,
        dragHandle = dragHandle,
        contentWindowInsets = contentWindowInsets,
        properties = properties,
        content = lastContent,
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BottomSheetMenu(
    modifier: Modifier = Modifier,
    state: MenuState,
    background: Color = Color.Unspecified,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false)
    val openedWithAppearance = state.appearance
    // Keep the Apple origin, but follow live dark/pure-black/accent changes while the sheet is open.
    val appearance = if (openedWithAppearance != null) {
        LocalAppleMusicAppearance.current ?: openedWithAppearance
    } else null
    PlayerAppearanceTheme(appearance) {
        BottomSheetMenuContent(
            modifier = modifier,
            state = state,
            sheetState = sheetState,
            background = if (background == Color.Unspecified) MaterialTheme.colorScheme.surface else background,
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BottomSheetMenuContent(
    modifier: Modifier = Modifier,
    state: MenuState,
    sheetState: SheetState,
    background: Color = MaterialTheme.colorScheme.surface,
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
            val nestUi = useNestUi()
            val original = LocalOriginalPlayerAppearance.current
            Box(
                modifier = Modifier
                    .padding(vertical = 12.dp)
                    .size(width = if (original && nestUi) 48.dp else 40.dp, height = if (original && nestUi) 5.dp else 4.dp)
                    .clip(if (original) RoundedCornerShape(if (nestUi) 3.dp else 2.dp) else RoundedCornerShape(100))
                    .then(
                        if (original && nestUi) {
                            Modifier.background(NestSunsetBrushHorizontal)
                        } else {
                            Modifier.background(MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = if (!original && nestUi) 0.32f else 0.4f))
                        },
                    )
            )
        },
        modifier = modifier.fillMaxHeight()
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
        ) {
            state.content(this)
        }
    }
}
