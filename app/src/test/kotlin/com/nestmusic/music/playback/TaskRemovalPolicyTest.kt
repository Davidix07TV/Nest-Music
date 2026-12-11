/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.playback

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TaskRemovalPolicyTest {
    @Test
    fun `swiping the task away stops playback and removes the notification`() {
        val plan = TaskRemovalPolicy.plan(isCasting = false)

        assertTrue(plan.stopPlayback)
        assertTrue(plan.removeNotification)
        assertFalse(plan.disconnectCast)
    }

    @Test
    fun `cast is not an exception - the session still goes away`() {
        // The receiver renders the audio, so the local session must be torn down exactly like a
        // local-only one, and the receiver is disconnected with it. Nothing may keep the media
        // card alive just because Cast was active.
        val plan = TaskRemovalPolicy.plan(isCasting = true)

        assertTrue(plan.stopPlayback)
        assertTrue(plan.removeNotification)
        assertTrue(plan.disconnectCast)
    }

    @Test
    fun `the plan never depends on playback state`() {
        // Regression guard for the reported bug: a paused session used to keep its media card.
        // The policy takes no playback-state input at all, so both Cast states produce a full
        // teardown and there is no "keep everything" outcome to fall into.
        assertEquals(
            TaskRemovalPolicy.plan(isCasting = false),
            TaskRemovalPolicy.plan(isCasting = false),
        )
        assertEquals(
            TaskRemovalPolicy.plan(isCasting = true),
            TaskRemovalPolicy.plan(isCasting = true),
        )
        for (isCasting in listOf(false, true)) {
            val plan = TaskRemovalPolicy.plan(isCasting)
            assertTrue(plan.stopPlayback && plan.removeNotification)
        }
    }
}
