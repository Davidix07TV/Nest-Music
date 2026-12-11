/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.nestmusic.music.R
import androidx.compose.ui.unit.sp
import com.nestmusic.music.ui.theme.NestSpacing
import com.nestmusic.music.ui.theme.useNestUi

@Composable
fun NavigationTitle(
    title: String,
    modifier: Modifier = Modifier,
    label: String? = null,
    thumbnail: (@Composable () -> Unit)? = null,
    onClick: (() -> Unit)? = null,
    onPlayAllClick: (() -> Unit)? = null,
) {
    val nestUi = useNestUi()
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(if (nestUi) 10.dp else 12.dp),
        modifier = modifier
            .fillMaxWidth()
            .windowInsetsPadding(WindowInsets.systemBars.only(WindowInsetsSides.Horizontal))
            .clickable(enabled = onClick != null) {
                onClick?.invoke()
            }
            .padding(
                start = if (nestUi) NestSpacing.gutter else 12.dp,
                end = if (nestUi) NestSpacing.gutter - 4.dp else 12.dp,
                top = if (nestUi) 20.dp else 12.dp,
                bottom = if (nestUi) NestSpacing.titleToContent else 12.dp,
            )
    ) {
        thumbnail?.invoke()

        Column(
            verticalArrangement = Arrangement.spacedBy(if (nestUi) 2.dp else 0.dp),
            modifier = Modifier.weight(1f)
        ) {
            label?.let { label ->
                Text(
                    text = if (nestUi) label.uppercase() else label,
                    style = if (nestUi) {
                        MaterialTheme.typography.labelSmall.copy(letterSpacing = 1.1.sp)
                    } else {
                        MaterialTheme.typography.labelLarge
                    },
                    color = if (nestUi) {
                        MaterialTheme.colorScheme.onSurfaceVariant
                    } else {
                        MaterialTheme.colorScheme.onSurface
                    },
                    overflow = TextOverflow.Ellipsis,
                    maxLines = 1,
                )
            }

            Text(
                text = title,
                style = if (nestUi) MaterialTheme.typography.titleLarge else MaterialTheme.typography.titleLarge,
                fontWeight = if (nestUi) FontWeight.SemiBold else FontWeight.Bold,
                color = if (nestUi) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.primary,
                overflow = TextOverflow.Ellipsis,
                maxLines = 1,
            )
        }

        onPlayAllClick?.let { playAllClick ->
            OutlinedButton(
                onClick = playAllClick,
                shape = if (nestUi) RoundedCornerShape(999.dp) else RoundedCornerShape(12.dp),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.5f)),
                colors = ButtonDefaults.outlinedButtonColors(
                    contentColor = MaterialTheme.colorScheme.primary
                ),
                contentPadding = PaddingValues(horizontal = if (nestUi) 14.dp else 12.dp, vertical = if (nestUi) 4.dp else 2.dp),
                modifier = Modifier
                    .height(if (nestUi) 28.dp else 24.dp)
            ) {
                Text(
                    text = stringResource(R.string.play_all),
                    style = MaterialTheme.typography.labelSmall
                )
            }
        }

        if (onClick != null) {
            Icon(
                painter = painterResource(R.drawable.arrow_forward),
                contentDescription = null,
                tint = if (nestUi) {
                    MaterialTheme.colorScheme.onSurfaceVariant
                } else {
                    MaterialTheme.colorScheme.primary
                },
                modifier = Modifier.size(18.dp),
            )
        }
    }
}
