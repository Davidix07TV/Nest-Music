/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.playback

/**
 * What [MusicService.onTaskRemoved] must do when the user swipes the task out of the recent-apps
 * screen. `Service.onTaskRemoved` is only called for that gesture: Home, Recents and switching
 * apps never reach it, so background playback is unaffected.
 */
internal data class TaskRemovalPlan(
    /** Stop the local player (and, through the player listeners, persist the queue). */
    val stopPlayback: Boolean,
    /** End a Cast session, because the receiver renders the audio on another device. */
    val disconnectCast: Boolean,
    /** Drop the session, the notification and the foreground service. */
    val removeNotification: Boolean,
)

internal object TaskRemovalPolicy {
    /**
     * Removing the task always stops playback and always removes the media card, paused or
     * playing. Cast is not an exception: the local session goes away in every case and the
     * receiver is disconnected along with it, so the audio does not keep playing on the TV or
     * speaker.
     *
     * There is intentionally no playback-state input, so no state can keep a stale media card
     * alive in the system media controls.
     */
    fun plan(isCasting: Boolean): TaskRemovalPlan =
        TaskRemovalPlan(
            stopPlayback = true,
            disconnectCast = isCasting,
            removeNotification = true,
        )
}
