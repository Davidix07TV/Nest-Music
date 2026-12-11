/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Pins the "discreet Wrapped" rules: at most one card per year, only in the year-end window,
 * and only while the user keeps the reminder enabled. Nothing here may ever make Wrapped show
 * up on its own again after the year has been seen.
 */
class WrappedVisibilityTest {

    @Test
    fun `offers the card once inside the year end window`() {
        assertTrue(
            WrappedVisibility.shouldOfferCard(
                wantsReminder = true,
                seenYear = "",
                year = 2025,
                inYearEndWindow = true,
            ),
        )
    }

    @Test
    fun `never offers the card for a year that was already seen`() {
        assertFalse(
            WrappedVisibility.shouldOfferCard(
                wantsReminder = true,
                seenYear = "2025",
                year = 2025,
                inYearEndWindow = true,
            ),
        )
    }

    @Test
    fun `a new year is offered again`() {
        assertTrue(
            WrappedVisibility.shouldOfferCard(
                wantsReminder = true,
                seenYear = "2024",
                year = 2025,
                inYearEndWindow = true,
            ),
        )
    }

    @Test
    fun `never offers the card outside the year end window`() {
        assertFalse(
            WrappedVisibility.shouldOfferCard(
                wantsReminder = true,
                seenYear = "",
                year = 2025,
                inYearEndWindow = false,
            ),
        )
    }

    @Test
    fun `respects the reminder preference`() {
        assertFalse(
            WrappedVisibility.shouldOfferCard(
                wantsReminder = false,
                seenYear = "",
                year = 2025,
                inYearEndWindow = true,
            ),
        )
    }
}
