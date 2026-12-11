package com.nestmusic.music.ui.component

import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import com.nestmusic.music.ui.theme.PlayerAppearance
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

/** State routing only; theme rendering and sheet animations need device/Compose tests. */
class PlayerOverlayStateTest {
    private val appearance = PlayerAppearance(darkColorScheme(), Typography(), Shapes())
    private val content: @Composable ColumnScope.() -> Unit = {}

    @Test
    fun appleMenuUsesExistingHostAndRetainsAppearanceThroughDismissal() {
        val host = MenuState()
        val apple = host.scopedTo(appearance)
        apple.show(content)
        assertTrue(host.isVisible)
        assertTrue(apple.isVisible)
        assertSame(content, host.content)
        assertSame(appearance, host.appearance)
        apple.dismiss()
        assertFalse(host.isVisible)
        assertSame(appearance, host.appearance)
    }

    @Test
    fun normalMenuOpeningResetsAppleAppearance() {
        val host = MenuState()
        host.scopedTo(appearance).show(content)
        host.show(content)
        assertTrue(host.isVisible)
        assertNull(host.appearance)
    }

    @Test
    fun nestedScopedMenuStillUsesOneHostAndAllowsHostDismissal() {
        val host = MenuState()
        val nested = host.scopedTo(appearance).scopedTo(appearance)
        nested.show(content)
        assertSame(content, host.content)
        assertSame(appearance, host.appearance)
        host.isVisible = false
        assertFalse(nested.isVisible)
    }

    @Test
    fun appleDetailsPageUsesExistingHostThenResetsForAppOpening() {
        val host = BottomSheetPageState()
        val apple = host.scopedTo(appearance)
        apple.show(content)
        assertSame(content, host.content)
        assertSame(appearance, host.appearance)
        apple.dismiss()
        assertFalse(host.isVisible)
        assertSame(appearance, host.appearance)
        host.show(content)
        assertNull(host.appearance)
        assertTrue(apple.isVisible)
    }
}
