/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.nestmusic.music.R
import com.nestmusic.music.utils.ListeningInsights
import com.nestmusic.music.utils.LISTENING_HEATMAP_WEEKS
import com.nestmusic.music.utils.MAX_DAILY_LISTENING_GOAL_MINUTES
import com.nestmusic.music.utils.MIN_DAILY_LISTENING_GOAL_MINUTES
import com.nestmusic.music.utils.listeningHeatmapLevel
import com.nestmusic.music.utils.listeningHeatmapStart
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable
fun ListeningInsightsCard(
    insights: ListeningInsights,
    dailyGoalMinutes: Int,
    onDailyGoalChange: (Int) -> Unit,
    modifier: Modifier = Modifier,
    today: LocalDate = LocalDate.now(),
) {
    var showGoalDialog by rememberSaveable { mutableStateOf(false) }
    var selectedEpochDay by rememberSaveable { mutableStateOf(today.toEpochDay()) }
    val selectedDate = LocalDate.ofEpochDay(selectedEpochDay)

    val goalMs = dailyGoalMinutes.coerceAtLeast(1) * 60_000L
    val goalReached = insights.todayPlayTimeMs >= goalMs
    val progress = (insights.todayPlayTimeMs.toFloat() / goalMs.toFloat()).coerceIn(0f, 1f)
    val remainingMinutes =
        ((goalMs - insights.todayPlayTimeMs).coerceAtLeast(0L) + 59_999L) / 60_000L

    val dayDescriptionFormatter = remember { DateTimeFormatter.ofPattern("d MMMM yyyy", Locale.getDefault()) }
    val selectedDateFormatter = remember { DateTimeFormatter.ofPattern("EEE d MMM", Locale.getDefault()) }
    val heatmapStart = remember(today) { listeningHeatmapStart(today) }
    val cellShape = RoundedCornerShape(4.dp)
    val primary = MaterialTheme.colorScheme.primary
    val onSurface = MaterialTheme.colorScheme.onSurface

    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        tonalElevation = 0.dp,
    ) {
        Column(
            modifier =
                Modifier
                    .fillMaxWidth()
                    .padding(18.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.Top,
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = stringResource(R.string.stats_listening_streak),
                        style = MaterialTheme.typography.titleSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(
                            text = insights.currentStreak.toString(),
                            style = MaterialTheme.typography.headlineLarge,
                            fontWeight = FontWeight.Bold,
                            color = if (insights.currentStreak > 0) primary else onSurface,
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text =
                                pluralStringResource(
                                    R.plurals.stats_streak_days,
                                    insights.currentStreak,
                                    insights.currentStreak,
                                ),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(bottom = 5.dp),
                        )
                    }
                    Text(
                        text = stringResource(R.string.stats_best_streak, insights.bestStreak),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }

                Column(horizontalAlignment = Alignment.End) {
                    Text(
                        text = stringResource(R.string.today),
                        style = MaterialTheme.typography.titleSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = stringResource(R.string.stats_minutes, insights.todayMinutes),
                        style = MaterialTheme.typography.headlineLarge,
                        fontWeight = FontWeight.Bold,
                        color = if (goalReached) primary else onSurface,
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    val goalLabel = stringResource(R.string.stats_daily_goal_value, dailyGoalMinutes)
                    val editGoalLabel = stringResource(R.string.stats_edit_goal)
                    Surface(
                        shape = RoundedCornerShape(50),
                        color = MaterialTheme.colorScheme.surfaceContainerHighest,
                        modifier =
                            Modifier
                                .clip(RoundedCornerShape(50))
                                .clickable(onClickLabel = editGoalLabel) { showGoalDialog = true },
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                painter = painterResource(R.drawable.edit),
                                contentDescription = null,
                                modifier = Modifier.size(13.dp),
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(
                                text = goalLabel,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(14.dp))

            Box(
                modifier =
                    Modifier
                        .fillMaxWidth()
                        .height(8.dp)
                        .clip(RoundedCornerShape(50))
                        .background(onSurface.copy(alpha = 0.10f)),
            ) {
                if (progress > 0f) {
                    Box(
                        modifier =
                            Modifier
                                .fillMaxWidth(progress)
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(50))
                                .background(primary),
                    )
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (goalReached) {
                    Icon(
                        painter = painterResource(R.drawable.check),
                        contentDescription = null,
                        modifier = Modifier.size(16.dp),
                        tint = primary,
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = stringResource(R.string.stats_goal_reached),
                        style = MaterialTheme.typography.bodySmall,
                        color = primary,
                        fontWeight = FontWeight.SemiBold,
                    )
                } else {
                    Text(
                        text = stringResource(R.string.stats_goal_remaining, remainingMinutes.toInt()),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }

            Spacer(modifier = Modifier.height(16.dp))
            HorizontalDivider(color = onSurface.copy(alpha = 0.08f))
            Spacer(modifier = Modifier.height(14.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = stringResource(R.string.stats_heatmap_title),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold,
                )
                Text(
                    text = stringResource(R.string.stats_heatmap_range, LISTENING_HEATMAP_WEEKS),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            Spacer(modifier = Modifier.height(12.dp))

            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                for (dayOfWeek in 0..6) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(3.dp),
                    ) {
                        for (week in 0 until LISTENING_HEATMAP_WEEKS) {
                            val date = heatmapStart.plusDays((week * 7 + dayOfWeek).toLong())
                            if (date.isAfter(today)) {
                                Spacer(
                                    modifier =
                                        Modifier
                                            .weight(1f)
                                            .aspectRatio(1f),
                                )
                            } else {
                                val day = insights.days[date]
                                val level = listeningHeatmapLevel(day?.playTimeMs ?: 0L, dailyGoalMinutes)
                                val cellColor = heatmapColor(level, primary, onSurface)
                                val selected = date == selectedDate
                                val description =
                                    stringResource(
                                        R.string.stats_heatmap_day_description,
                                        date.format(dayDescriptionFormatter),
                                        day?.minutes ?: 0,
                                    )
                                Box(
                                    modifier =
                                        Modifier
                                            .weight(1f)
                                            .aspectRatio(1f)
                                            .clip(cellShape)
                                            .background(cellColor)
                                            .then(
                                                if (selected) {
                                                    Modifier.border(1.5.dp, onSurface, cellShape)
                                                } else {
                                                    Modifier
                                                },
                                            ).clickable { selectedEpochDay = date.toEpochDay() }
                                            .semantics { contentDescription = description },
                                )
                            }
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = stringResource(R.string.stats_heatmap_less),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Spacer(modifier = Modifier.width(6.dp))
                for (level in 0..4) {
                    Box(
                        modifier =
                            Modifier
                                .padding(horizontal = 2.dp)
                                .size(10.dp)
                                .clip(RoundedCornerShape(3.dp))
                                .background(heatmapColor(level, primary, onSurface)),
                    )
                }
                Spacer(modifier = Modifier.width(6.dp))
                Text(
                    text = stringResource(R.string.stats_heatmap_more),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            Spacer(modifier = Modifier.height(12.dp))

            val selectedDay = insights.days[selectedDate]
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = MaterialTheme.colorScheme.surfaceContainerHighest,
            ) {
                Column(
                    modifier =
                        Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = selectedDate.format(selectedDateFormatter),
                            style = MaterialTheme.typography.labelLarge,
                            fontWeight = FontWeight.SemiBold,
                        )
                        if (selectedDay != null) {
                            Text(
                                text = stringResource(R.string.stats_minutes, selectedDay.minutes),
                                style = MaterialTheme.typography.labelLarge,
                                color = primary,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(4.dp))
                    val topSong =
                        listOfNotNull(
                            selectedDay?.topSongTitle?.takeIf { it.isNotBlank() },
                            selectedDay?.topSongArtist?.takeIf { it.isNotBlank() },
                        ).joinToString(" · ")
                    Text(
                        text =
                            when {
                                selectedDay == null -> stringResource(R.string.stats_heatmap_empty)
                                topSong.isNotBlank() -> stringResource(R.string.stats_heatmap_top_song, topSong)
                                else -> stringResource(R.string.stats_heatmap_empty)
                            },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }

    if (showGoalDialog) {
        DailyGoalDialog(
            currentGoalMinutes = dailyGoalMinutes,
            onDismiss = { showGoalDialog = false },
            onConfirm = { minutes ->
                onDailyGoalChange(minutes)
                showGoalDialog = false
            },
        )
    }
}

@Composable
private fun DailyGoalDialog(
    currentGoalMinutes: Int,
    onDismiss: () -> Unit,
    onConfirm: (Int) -> Unit,
) {
    var input by remember(currentGoalMinutes) { mutableStateOf(currentGoalMinutes.toString()) }
    val parsedGoal = input.toIntOrNull()
    val isValid = parsedGoal != null && parsedGoal in MIN_DAILY_LISTENING_GOAL_MINUTES..MAX_DAILY_LISTENING_GOAL_MINUTES

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.stats_goal_dialog_title)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(
                    text = stringResource(R.string.stats_goal_dialog_desc),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(30, 60, 90, 120).forEach { preset ->
                        FilterChip(
                            selected = parsedGoal == preset,
                            onClick = { input = preset.toString() },
                            label = { Text(preset.toString()) },
                        )
                    }
                }
                OutlinedTextField(
                    value = input,
                    onValueChange = { value ->
                        if (value.length <= 4 && value.all { it.isDigit() }) {
                            input = value
                        }
                    },
                    label = { Text(stringResource(R.string.stats_goal_minutes_label)) },
                    supportingText = {
                        Text(
                            stringResource(
                                R.string.stats_goal_range,
                                MIN_DAILY_LISTENING_GOAL_MINUTES,
                                MAX_DAILY_LISTENING_GOAL_MINUTES,
                            ),
                        )
                    },
                    singleLine = true,
                    isError = input.isNotEmpty() && !isValid,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        },
        confirmButton = {
            TextButton(
                onClick = { parsedGoal?.let(onConfirm) },
                enabled = isValid,
            ) {
                Text(stringResource(R.string.save))
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text(stringResource(R.string.cancel))
            }
        },
    )
}

private fun heatmapColor(
    level: Int,
    primary: Color,
    onSurface: Color,
): Color =
    when (level) {
        1 -> primary.copy(alpha = 0.28f)
        2 -> primary.copy(alpha = 0.48f)
        3 -> primary.copy(alpha = 0.72f)
        4 -> primary
        else -> onSurface.copy(alpha = 0.08f)
    }
