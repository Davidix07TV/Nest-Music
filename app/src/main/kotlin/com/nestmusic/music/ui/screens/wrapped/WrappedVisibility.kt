/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

/**
 * When the Home entry point for Wrapped may be offered.
 *
 * Wrapped is deliberately discreet: it is a once-a-year suggestion, never a permanent banner
 * and never something that opens itself. The rules are kept here, free of Android and Compose
 * types, so they can be pinned by a unit test.
 */
object WrappedVisibility {
    /**
     * @param wantsReminder the "Yearly Wrapped reminder" preference.
     * @param seenYear the Wrapped year the user already opened or dismissed (`""` if none).
     * @param year the Wrapped year being offered.
     * @param inYearEndWindow whether the calendar is inside the year-end window.
     */
    fun shouldOfferCard(
        wantsReminder: Boolean,
        seenYear: String,
        year: Int,
        inYearEndWindow: Boolean,
    ): Boolean {
        if (!wantsReminder) return false
        if (!inYearEndWindow) return false
        return seenYear != year.toString()
    }
}
