/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.utils

import java.time.LocalDate
import java.time.LocalDateTime

const val DEFAULT_DAILY_LISTENING_GOAL_MINUTES = 60
const val MIN_DAILY_LISTENING_GOAL_MINUTES = 5
const val MAX_DAILY_LISTENING_GOAL_MINUTES = 720
const val LISTENING_HEATMAP_WEEKS = 16

data class ListeningPlay(
    val songId: String,
    val title: String,
    val artist: String,
    val timestamp: LocalDateTime,
    val playTimeMs: Long,
)

data class ListeningDay(
    val date: LocalDate,
    val playTimeMs: Long,
    val playCount: Int,
    val topSongId: String?,
    val topSongTitle: String?,
    val topSongArtist: String?,
) {
    val minutes: Int
        get() = (playTimeMs / 60_000L).toInt()
}

data class ListeningInsights(
    val days: Map<LocalDate, ListeningDay> = emptyMap(),
    val currentStreak: Int = 0,
    val bestStreak: Int = 0,
    val todayPlayTimeMs: Long = 0L,
) {
    val todayMinutes: Int
        get() = (todayPlayTimeMs / 60_000L).toInt()
}

object ListeningInsightsCalculator {
    fun calculate(
        plays: List<ListeningPlay>,
        today: LocalDate = LocalDate.now(),
    ): ListeningInsights {
        val days =
            plays
                .filter { it.playTimeMs > 0L }
                .groupBy { it.timestamp.toLocalDate() }
                .mapValues { (date, dayPlays) ->
                    val topSongId =
                        dayPlays
                            .groupBy { it.songId }
                            .mapValues { (_, songPlays) -> songPlays.sumOf { it.playTimeMs } }
                            .entries
                            .sortedWith(
                                compareByDescending<Map.Entry<String, Long>> { it.value }
                                    .thenBy { it.key },
                            ).first()
                            .key
                    val topSongPlay = dayPlays.first { it.songId == topSongId }
                    ListeningDay(
                        date = date,
                        playTimeMs = dayPlays.sumOf { it.playTimeMs },
                        playCount = dayPlays.size,
                        topSongId = topSongId,
                        topSongTitle = topSongPlay.title,
                        topSongArtist = topSongPlay.artist,
                    )
                }

        return ListeningInsights(
            days = days,
            currentStreak = currentStreak(days, today),
            bestStreak = bestStreak(days),
            todayPlayTimeMs = days[today]?.playTimeMs ?: 0L,
        )
    }

    private fun currentStreak(
        days: Map<LocalDate, ListeningDay>,
        today: LocalDate,
    ): Int {
        // Before the first play of the day the streak still belongs to yesterday.
        var cursor =
            when {
                today in days -> today
                today.minusDays(1) in days -> today.minusDays(1)
                else -> return 0
            }
        var streak = 0
        while (cursor in days) {
            streak++
            cursor = cursor.minusDays(1)
        }
        return streak
    }

    private fun bestStreak(days: Map<LocalDate, ListeningDay>): Int {
        var best = 0
        var run = 0
        var previous: LocalDate? = null
        for (date in days.keys.sorted()) {
            run = if (previous != null && date == previous.plusDays(1)) run + 1 else 1
            if (run > best) best = run
            previous = date
        }
        return best
    }
}

fun clampDailyListeningGoal(minutes: Int): Int =
    minutes.coerceIn(MIN_DAILY_LISTENING_GOAL_MINUTES, MAX_DAILY_LISTENING_GOAL_MINUTES)

fun listeningHeatmapStart(
    today: LocalDate,
    weeks: Int = LISTENING_HEATMAP_WEEKS,
): LocalDate =
    today
        .minusDays((today.dayOfWeek.value - 1).toLong())
        .minusWeeks((weeks - 1).coerceAtLeast(0).toLong())

fun listeningHeatmapLevel(
    playTimeMs: Long,
    dailyGoalMinutes: Int,
): Int {
    if (playTimeMs <= 0L) return 0
    val goalMs = dailyGoalMinutes.coerceAtLeast(1) * 60_000f
    val fraction = playTimeMs / goalMs
    return when {
        fraction < 0.25f -> 1
        fraction < 0.5f -> 2
        fraction < 1f -> 3
        else -> 4
    }
}
