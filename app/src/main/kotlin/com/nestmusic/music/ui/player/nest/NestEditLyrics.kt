package com.nestmusic.music.ui.player.nest

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.R
import com.nestmusic.music.lyrics.LyricsEntry
import java.util.Locale
import kotlin.math.PI
import kotlin.math.sin

/**
 * A full-screen, time-driven lyric edit. Unlike [NestLyricsPanel], this surface keeps the current
 * line in the centre of the screen and treats each word as a small shot: words enter with a soft
 * scale/rotation, pulse while they are sung, and leave together when the next line arrives.
 *
 * Word timestamps are used when they exist. For line-only LRC lyrics the words are spaced across
 * the line's display duration, so the edit still works without a TTML/BetterLyrics source.
 */
@Composable
internal fun EditLyricsPanel(
    lines: List<NestLyricLine>,
    rawEntries: List<LyricsEntry>,
    clock: State<Long>,
    showRomanized: Boolean,
    showTranslated: Boolean,
    onToggleRomanized: (() -> Unit)?,
    onToggleTranslated: (() -> Unit)?,
    onSeekToMs: (Long) -> Unit,
    onLineLongPress: ((LyricsEntry) -> Unit)?,
    onToggleEdit: () -> Unit,
    bottomPadding: Dp = 32.dp,
    modifier: Modifier = Modifier,
) {
    val editLines = remember(lines) { lines.toEditLines() }
    if (editLines.isEmpty()) return

    val activeIndex by remember(editLines, clock) {
        derivedStateOf {
            editLines.indexOfLast { it.startMs <= clock.value }.coerceAtLeast(0)
        }
    }
    val ink = LocalPlayerInk.current.value
    val haptics = LocalHapticFeedback.current

    Box(modifier = modifier.fillMaxSize()) {
        // The mesh drift gives the edit a living, video-like backdrop without downloading or
        // decoding a video.
        NestArtworkMeshBackdrop(
            artworkModel = null,
            liveFrameBitmap = null,
            fallbackPalette = remember {
                listOf(
                    Color(0xFF29213F),
                    Color(0xFF17324A),
                    Color(0xFF462443),
                    Color(0xFF111827),
                )
            },
            isPlaying = true,
            dimScrimAlpha = 0.42f,
            modifier = Modifier.fillMaxSize(),
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 24.dp)
                .padding(top = 48.dp, bottom = bottomPadding + 76.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            AnimatedContent(
                targetState = activeIndex,
                transitionSpec = {
                    val direction = if (targetState >= initialState) 1 else -1
                    val enter = tween<androidx.compose.ui.unit.IntOffset>(
                        durationMillis = 460,
                        easing = FastOutSlowInEasing,
                    )
                    val exit = tween<androidx.compose.ui.unit.IntOffset>(
                        durationMillis = 300,
                        easing = FastOutSlowInEasing,
                    )
                    (fadeIn(tween(380)) + slideInVertically(enter) { (it * direction * 0.16f).toInt() }) togetherWith
                        (fadeOut(tween(240)) + slideOutVertically(exit) { (-it * direction * 0.10f).toInt() })
                },
                label = "nestEditLyricLine",
                modifier = Modifier.fillMaxWidth(),
            ) { index ->
                val line = editLines.getOrNull(index)
                if (line != null) {
                    EditLineContent(
                        line = line,
                        rawEntry = rawEntries.getOrNull(line.source.sourceEntryIndex),
                        clock = clock,
                        showRomanized = showRomanized,
                        showTranslated = showTranslated,
                        onSeekToMs = onSeekToMs,
                        onLineLongPress = onLineLongPress,
                    )
                }
            }

            // A quiet next-line preview makes the current shot feel like part of a continuous edit.
            editLines.getOrNull(activeIndex + 1)?.let { next ->
                Text(
                    text = next.source.text,
                    style = MaterialTheme.typography.titleSmall.copy(
                        fontWeight = FontWeight.SemiBold,
                    ),
                    color = ink.copy(alpha = 0.24f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 28.dp),
                )
            }
        }

        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = bottomPadding + 12.dp),
        ) {
            if (onToggleTranslated != null) {
                EditRoundButton(
                    selected = showTranslated,
                    onClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onToggleTranslated()
                    },
                ) {
                    Icon(
                        painter = painterResource(R.drawable.nest_translate),
                        contentDescription = stringResource(R.string.ai_lyrics_translation),
                        tint = if (showTranslated) Color.Black else ink,
                        modifier = Modifier.size(19.dp),
                    )
                }
            }
            if (onToggleRomanized != null) {
                EditRoundButton(
                    selected = showRomanized,
                    onClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onToggleRomanized()
                    },
                ) {
                    Text(
                        text = "Aa",
                        style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold),
                        color = if (showRomanized) Color.Black else ink,
                    )
                }
            }
            EditModeToggle(
                editMode = true,
                onToggle = onToggleEdit,
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun EditLineContent(
    line: EditLine,
    rawEntry: LyricsEntry?,
    clock: State<Long>,
    showRomanized: Boolean,
    showTranslated: Boolean,
    onSeekToMs: (Long) -> Unit,
    onLineLongPress: ((LyricsEntry) -> Unit)?,
) {
    val ink = LocalPlayerInk.current.value
    val haptics = LocalHapticFeedback.current
    val now = clock.value
    val romanized by (rawEntry?.romanizedTextFlow)?.collectAsState() ?: remember(rawEntry) { mutableStateOf(null) }
    val translated by (rawEntry?.translatedTextFlow)?.collectAsState() ?: remember(rawEntry) { mutableStateOf(null) }
    val subText = when {
        showTranslated && !translated.isNullOrBlank() -> translated
        showRomanized && !romanized.isNullOrBlank() -> romanized
        else -> null
    }
    val longClick: (() -> Unit)? = rawEntry?.let { entry ->
        onLineLongPress?.let { callback ->
            val action: () -> Unit = {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                callback(entry)
            }
            action
        }
    }

    val fontSize = when {
        line.source.text.length > 72 -> 29.sp
        line.source.text.length > 46 -> 34.sp
        else -> 40.sp
    }
    val style = TextStyle(
        fontSize = fontSize,
        lineHeight = fontSize * 1.16f,
        fontWeight = FontWeight.Black,
        textAlign = TextAlign.Center,
        shadow = Shadow(color = ink.copy(alpha = 0.24f), blurRadius = 18f),
    )

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier
            .fillMaxWidth()
            .combinedClickable(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onSeekToMs(line.source.timeMs)
                },
                onLongClick = longClick,
            ),
    ) {
        FlowRow(
            horizontalArrangement = Arrangement.Center,
            verticalArrangement = Arrangement.spacedBy(2.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 12.dp),
        ) {
            line.words.forEachIndexed { index, word ->
                EditWordView(
                    word = word,
                    index = index,
                    now = now,
                    lineEndMs = line.endMs,
                    style = style,
                    color = ink,
                )
            }
        }

        if (subText != null && subText.differsFrom(line.source.text)) {
            Text(
                text = subText,
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                color = ink.copy(alpha = 0.68f),
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 12.dp),
            )
        }
        line.source.background?.let { backing ->
            Text(
                text = backing.text,
                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                color = ink.copy(alpha = 0.46f),
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 10.dp),
            )
        }
    }
}

@Composable
private fun EditWordView(
    word: EditWord,
    index: Int,
    now: Long,
    lineEndMs: Long,
    style: TextStyle,
    color: Color,
) {
    val density = LocalDensity.current
    val enter = smooth01(((now - word.startMs).toFloat() + 100f) / 360f)
    val exit = smooth01((now - (lineEndMs - 260L)).toFloat() / 320f)
    val activeProgress = ((now - word.startMs).toFloat() /
        (word.endMs - word.startMs).coerceAtLeast(1L).toFloat()).coerceIn(0f, 1f)
    val pulse = if (now >= word.startMs && now <= word.endMs) {
        sin(PI.toFloat() * activeProgress)
    } else {
        0f
    }
    val upcoming = now < word.startMs
    val alpha = ((if (upcoming) 0.10f else 0.28f + 0.72f * enter) *
        (1f - 0.72f * exit)).coerceIn(0f, 1f)
    val scale = 0.84f + 0.16f * enter + 0.06f * pulse
    val risePx = with(density) { 18.dp.toPx() }
    val pulsePx = with(density) { 5.dp.toPx() }
    val direction = if (index % 2 == 0) -1f else 1f

    Text(
        text = word.text,
        style = style,
        color = color.copy(alpha = alpha),
        maxLines = 1,
        overflow = TextOverflow.Clip,
        modifier = Modifier
            .graphicsLayer {
                this.scaleX = scale
                this.scaleY = scale
                translationY = (1f - enter) * risePx - pulse * pulsePx
                rotationZ = (1f - enter) * direction * 5f + pulse * direction * 1.5f
            }
            .padding(horizontal = 3.dp, vertical = 5.dp),
    )
}

@Composable
internal fun EditModeToggle(
    editMode: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val ink = LocalPlayerInk.current.value
    val haptics = LocalHapticFeedback.current
    val label = stringResource(if (editMode) R.string.lyrics_normal_mode else R.string.lyrics_edit_mode)
    Row(
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier
            .clip(RoundedCornerShape(50))
            .background(if (editMode) ink.copy(alpha = 0.88f) else ink.copy(alpha = 0.16f))
            .clickable {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onToggle()
            }
            .padding(horizontal = 12.dp, vertical = 9.dp),
    ) {
        Icon(
            painter = painterResource(if (editMode) R.drawable.lyrics else R.drawable.slow_motion_video),
            contentDescription = label,
            tint = if (editMode) Color.Black else ink,
            modifier = Modifier.size(16.dp),
        )
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
            color = if (editMode) Color.Black else ink,
        )
    }
}

@Composable
private fun EditRoundButton(
    selected: Boolean,
    onClick: () -> Unit,
    content: @Composable () -> Unit,
) {
    val ink = LocalPlayerInk.current.value
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(36.dp)
            .clip(CircleShape)
            .background(if (selected) ink.copy(alpha = 0.88f) else ink.copy(alpha = 0.16f))
            .clickable(onClick = onClick),
    ) {
        content()
    }
}

private data class EditWord(
    val text: String,
    val startMs: Long,
    val endMs: Long,
)

private data class EditLine(
    val source: NestLyricLine,
    val words: List<EditWord>,
    val startMs: Long,
    val endMs: Long,
)

private fun List<NestLyricLine>.toEditLines(): List<EditLine> {
    val sungLines = filter { !it.isGap && it.text.isNotBlank() }
    return sungLines.mapIndexed { index, line ->
        val start = line.timeMs
        val nextStart = sungLines.getOrNull(index + 1)?.timeMs
        val wordCount = line.words.size.takeIf { it > 0 }
            ?: Regex("\\S+").findAll(line.text).count().coerceAtLeast(1)
        val estimatedDuration = (1_800L + wordCount * 180L).coerceAtMost(6_000L)
        val naturalEnd = line.endMs.takeIf { it > start } ?: (start + estimatedDuration)
        val end = nextStart?.takeIf { it > start } ?: (naturalEnd + 900L).coerceAtLeast(start + 1_200L)
        val words = if (line.words.isNotEmpty()) {
            line.words.map { word ->
                val wordStart = word.startMs.coerceAtLeast(start).coerceAtMost(end)
                val wordEnd = word.endMs.coerceAtLeast(wordStart + 1L).coerceAtMost(end)
                EditWord(word.text, wordStart, wordEnd.coerceAtLeast(wordStart + 1L))
            }.filter { it.text.isNotBlank() }
        } else {
            val tokens = Regex("\\S+").findAll(line.text).map { it.value }.toList()
            val duration = (end - start).coerceAtLeast(1L)
            tokens.mapIndexed { tokenIndex, token ->
                val tokenStart = start + (duration * tokenIndex / tokens.size)
                val tokenEnd = start + (duration * (tokenIndex + 1) / tokens.size)
                EditWord(token, tokenStart, tokenEnd.coerceAtLeast(tokenStart + 1L))
            }
        }
        EditLine(line, words, start, end)
    }.filter { it.words.isNotEmpty() }
}

private fun smooth01(value: Float): Float {
    val t = value.coerceIn(0f, 1f)
    return t * t * (3f - 2f * t)
}

private fun String.differsFrom(original: String): Boolean =
    trim().lowercase(Locale.ROOT) != original.trim().lowercase(Locale.ROOT)
