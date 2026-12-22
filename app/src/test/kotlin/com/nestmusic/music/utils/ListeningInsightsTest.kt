package com.nestmusic.music.utils

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.LocalDateTime

class ListeningInsightsTest {
    private val today = LocalDate.of(2026, 12, 22)

    private fun play(
        songId: String,
        date: LocalDate,
        minutes: Int,
        title: String = "Song $songId",
        artist: String = "Artist $songId",
    ) = ListeningPlay(
        songId = songId,
        title = title,
        artist = artist,
        timestamp = date.atTime(20, 0),
        playTimeMs = minutes * 60_000L,
    )

    @Test
    fun currentStreak_countsTodayAndPreviousDays() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        play("a", today, 10),
                        play("a", today.minusDays(1), 10),
                        play("a", today.minusDays(2), 10),
                        play("a", today.minusDays(4), 10),
                    ),
                today = today,
            )

        assertEquals(3, insights.currentStreak)
        assertEquals(3, insights.bestStreak)
        assertEquals(10, insights.todayMinutes)
    }

    @Test
    fun currentStreak_keepsYesterdaysRunWhenTodayHasNoPlaysYet() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        play("a", today.minusDays(1), 20),
                        play("a", today.minusDays(2), 15),
                    ),
                today = today,
            )

        assertEquals(2, insights.currentStreak)
        assertEquals(2, insights.bestStreak)
        assertEquals(0, insights.todayMinutes)
    }

    @Test
    fun currentStreak_isZeroAfterAMissedDay() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays = listOf(play("a", today.minusDays(2), 20)),
                today = today,
            )

        assertEquals(0, insights.currentStreak)
        assertEquals(1, insights.bestStreak)
    }

    @Test
    fun bestStreak_keepsLongestHistoricalRun() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        play("a", today.minusDays(1), 5),
                        play("a", today, 5),
                        play("a", today.minusDays(10), 5),
                        play("a", today.minusDays(11), 5),
                        play("a", today.minusDays(12), 5),
                        play("a", today.minusDays(13), 5),
                    ),
                today = today,
            )

        assertEquals(2, insights.currentStreak)
        assertEquals(4, insights.bestStreak)
    }

    @Test
    fun groupsPlaysByDayAndPicksTopSongByTotalListeningTime() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        play("a", today, 2, title = "Short One", artist = "Artist A"),
                        play("b", today, 4, title = "Long One", artist = "Artist B"),
                        play("b", today, 3, title = "Long One", artist = "Artist B"),
                    ),
                today = today,
            )

        val day = insights.days[today]!!
        assertEquals(9, day.minutes)
        assertEquals(3, day.playCount)
        assertEquals("b", day.topSongId)
        assertEquals("Long One", day.topSongTitle)
        assertEquals("Artist B", day.topSongArtist)
    }

    @Test
    fun ignoresZeroDurationPlays() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        play("a", today, 0),
                        ListeningPlay("a", "Song a", "Artist a", today.minusDays(1).atTime(12, 0), 0L),
                    ),
                today = today,
            )

        assertTrue(insights.days.isEmpty())
        assertEquals(0, insights.currentStreak)
        assertEquals(0, insights.todayMinutes)
    }

    @Test
    fun heatmapStartAlignsToMondayAndCoversRequestedWeeks() {
        val start = listeningHeatmapStart(today, weeks = 16)

        assertEquals(DayOfWeek.MONDAY, start.dayOfWeek)
        assertFalse(start.isAfter(today))
        assertTrue(start.plusWeeks(16).isAfter(today))
        assertEquals(start.plusWeeks(15), today.minusDays((today.dayOfWeek.value - 1).toLong()))
    }

    @Test
    fun heatmapLevelScalesWithDailyGoal() {
        assertEquals(0, listeningHeatmapLevel(0L, 60))
        assertEquals(1, listeningHeatmapLevel(10 * 60_000L, 60))
        assertEquals(2, listeningHeatmapLevel(20 * 60_000L, 60))
        assertEquals(3, listeningHeatmapLevel(40 * 60_000L, 60))
        assertEquals(4, listeningHeatmapLevel(60 * 60_000L, 60))
        assertEquals(4, listeningHeatmapLevel(120 * 60_000L, 60))
    }

    @Test
    fun clampDailyListeningGoal_keepsValueInSupportedRange() {
        assertEquals(MIN_DAILY_LISTENING_GOAL_MINUTES, clampDailyListeningGoal(1))
        assertEquals(90, clampDailyListeningGoal(90))
        assertEquals(MAX_DAILY_LISTENING_GOAL_MINUTES, clampDailyListeningGoal(5000))
    }

    @Test
    fun timestampsOnDifferentDaysStaySeparate() {
        val insights =
            ListeningInsightsCalculator.calculate(
                plays =
                    listOf(
                        ListeningPlay("a", "Song", "Artist", LocalDateTime.of(2026, 12, 21, 23, 59), 30 * 60_000L),
                        ListeningPlay("a", "Song", "Artist", LocalDateTime.of(2026, 12, 22, 0, 1), 30 * 60_000L),
                    ),
                today = today,
            )

        assertEquals(30, insights.days[today.minusDays(1)]!!.minutes)
        assertEquals(30, insights.days[today]!!.minutes)
        assertEquals(2, insights.currentStreak)
    }
}
