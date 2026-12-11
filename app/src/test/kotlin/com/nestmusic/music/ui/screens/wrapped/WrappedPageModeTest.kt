/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Pins the page gate: no Wrapped slide may show numbers before the year is counted, and a failed
 * query must surface a retry instead of a page of zeros.
 */
class WrappedPageModeTest {

    @Test
    fun `a ready year shows content`() {
        assertEquals(WrappedPageMode.Content, wrappedPageMode(WrappedDataStatus.Ready))
    }

    @Test
    fun `an untouched year is loading, never content`() {
        assertEquals(WrappedPageMode.Loading, wrappedPageMode(WrappedDataStatus.Idle))
    }

    @Test
    fun `a year being counted is loading`() {
        assertEquals(WrappedPageMode.Loading, wrappedPageMode(WrappedDataStatus.Preparing))
    }

    @Test
    fun `a failed year asks for a retry`() {
        assertEquals(WrappedPageMode.Error, wrappedPageMode(WrappedDataStatus.Failed))
    }

    @Test
    fun `fresh state starts idle and not ready`() {
        val state = WrappedState()
        assertEquals(WrappedDataStatus.Idle, state.status)
        assertEquals(false, state.isDataReady)
    }
}
