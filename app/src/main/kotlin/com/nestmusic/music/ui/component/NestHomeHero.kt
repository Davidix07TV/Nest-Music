package com.nestmusic.music.ui.component

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.Player
import coil3.compose.AsyncImage
import com.nestmusic.music.LocalPlayerConnection
import com.nestmusic.music.R
import com.nestmusic.music.ui.theme.NestAppleRed
import com.nestmusic.music.ui.theme.NestCorners
import com.nestmusic.music.utils.joinToArtistString

/**
 * Home top block: four quick actions and the "now playing" resume card.
 *
 * The card is built around the artwork — an 84dp cover, the title in the interface typeface and a
 * single accent transport button — instead of a tinted glass panel with a blurred cover behind it.
 * It is the one place on Home where the accent is allowed, which is what makes it read as the
 * primary action rather than as another tile in a grid of tiles.
 */
@Composable
fun NestHomeHero(
    modifier: Modifier = Modifier,
    accountName: String? = null,
    onHistory: () -> Unit = {},
    onStats: () -> Unit = {},
    onRecognize: () -> Unit = {},
    onSearch: () -> Unit = {},
) {
    val playerConnection = LocalPlayerConnection.current ?: return
    val mediaMetadata by playerConnection.mediaMetadata.collectAsState()
    val isPlaying by playerConnection.isPlaying.collectAsState()
    val playbackState by playerConnection.playbackState.collectAsState()
    val onPlayPauseLabel = stringResource(if (isPlaying) R.string.pause else R.string.play)
    val onPlayPause = {
        if (playbackState == Player.STATE_ENDED) {
            playerConnection.player.seekTo(0, 0)
            playerConnection.player.playWhenReady = true
        } else {
            playerConnection.togglePlayPause()
        }
    }

    Column(modifier = modifier.fillMaxWidth()) {
        // Quick actions, one row, no cards.
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            AppleQuickChip(
                icon = R.drawable.history,
                label = stringResource(R.string.history),
                onClick = onHistory,
                modifier = Modifier.weight(1f),
            )
            AppleQuickChip(
                icon = R.drawable.stats,
                label = stringResource(R.string.stats),
                onClick = onStats,
                modifier = Modifier.weight(1f),
            )
            AppleQuickChip(
                icon = R.drawable.mic,
                label = stringResource(R.string.recognize_music),
                onClick = onRecognize,
                modifier = Modifier.weight(1f),
            )
            AppleQuickChip(
                icon = R.drawable.search,
                label = stringResource(R.string.search),
                onClick = onSearch,
                modifier = Modifier.weight(1f),
            )
        }

        val metadata = mediaMetadata
        if (metadata != null) {
            Spacer(Modifier.height(18.dp))

            val art = metadata.thumbnailUrl
            val cardShape = NestCorners.cardShape()

            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier =
                    Modifier
                        .fillMaxWidth()
                        .clip(cardShape)
                        // One surface, no border, no glow: the cover is the only thing that shines.
                        .background(MaterialTheme.colorScheme.surfaceContainer)
                        .clickable(onClickLabel = onPlayPauseLabel) { onPlayPause() }
                        .padding(10.dp),
            ) {
                // Artwork leads: 84dp, the largest element on the screen after the section titles.
                Box(
                    modifier =
                        Modifier
                            .size(84.dp)
                            .clip(NestCorners.coverShape())
                            .background(MaterialTheme.colorScheme.surfaceContainerHighest),
                ) {
                    if (art != null) {
                        AsyncImage(
                            model = art,
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize(),
                        )
                    } else {
                        Icon(
                            painter = painterResource(R.drawable.album),
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier =
                                Modifier
                                    .align(Alignment.Center)
                                    .size(26.dp),
                        )
                    }
                }

                Spacer(Modifier.width(14.dp))

                Column(
                    verticalArrangement = Arrangement.spacedBy(3.dp),
                    modifier = Modifier.weight(1f),
                ) {
                    Text(
                        text = stringResource(R.string.now_playing).uppercase(),
                        style = MaterialTheme.typography.labelSmall.copy(letterSpacing = 1.1.sp),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 1,
                    )
                    Text(
                        text = metadata.title,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold,
                        color = MaterialTheme.colorScheme.onSurface,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = metadata.artists.joinToArtistString(" ${stringResource(R.string.and)} ") { it.name },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }

                Spacer(Modifier.width(10.dp))

                // Round transport button keeps the accent for the one primary action on the screen.
                Box(
                    contentAlignment = Alignment.Center,
                    modifier =
                        Modifier
                            .size(46.dp)
                            .clip(CircleShape)
                            .background(NestAppleRed)
                            .clickable(onClickLabel = onPlayPauseLabel) { onPlayPause() },
                ) {
                    Icon(
                        painter = painterResource(if (isPlaying) R.drawable.pause else R.drawable.play),
                        contentDescription = stringResource(if (isPlaying) R.string.pause else R.string.play),
                        tint = Color.White,
                        modifier = Modifier.size(22.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun AppleQuickChip(
    icon: Int,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    // Quiet by design: no card, no border. A glyph and a label, aligned on one baseline, so four
    // actions read as a toolbar instead of four competing tiles.
    Column(
        modifier =
            modifier
                .clip(NestCorners.rowShape())
                .clickable(onClick = onClick)
                .padding(vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(
            painter = painterResource(icon),
            contentDescription = label,
            tint = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.size(21.dp),
        )
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}
