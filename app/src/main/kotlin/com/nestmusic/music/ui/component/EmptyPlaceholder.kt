/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.nestmusic.music.ui.theme.NestCorners
import com.nestmusic.music.ui.theme.NestSpacing
import com.nestmusic.music.ui.theme.useNestUi

/**
 * Empty and error states.
 *
 * Nest states are editorial rather than decorative: a small tinted badge, one line that names the
 * situation, an optional second line that says what to do next. They sit inside a bounded column
 * so the text keeps a readable measure on tablets instead of stretching across the screen.
 */
@Composable
fun EmptyPlaceholder(
    @DrawableRes icon: Int,
    text: String,
    modifier: Modifier = Modifier,
    description: String? = null,
) {
    val nestUi = useNestUi()
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier =
        modifier
            .fillMaxWidth()
            // An empty state lives inside a scrolling list item, so it sizes to its content and
            // centres within a bounded height instead of claiming the whole screen.
            .heightIn(min = if (nestUi) 320.dp else 280.dp)
            .padding(horizontal = NestSpacing.gutter, vertical = if (nestUi) 40.dp else 32.dp),
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier =
                Modifier
                    .size(if (nestUi) 52.dp else 64.dp)
                    .background(
                        color = if (nestUi) {
                            MaterialTheme.colorScheme.surfaceContainerHigh
                        } else {
                            androidx.compose.ui.graphics.Color.Transparent
                        },
                        shape = NestCorners.cardShape(),
                    ),
        ) {
            Icon(
                painter = painterResource(icon),
                contentDescription = null,
                tint = if (nestUi) {
                    MaterialTheme.colorScheme.onSurfaceVariant
                } else {
                    MaterialTheme.colorScheme.onBackground
                },
                modifier = Modifier.size(if (nestUi) 24.dp else 40.dp),
            )
        }

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier.widthIn(max = 340.dp),
        ) {
            Text(
                text = text,
                style = if (nestUi) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyLarge,
                fontWeight = if (nestUi) FontWeight.SemiBold else FontWeight.Normal,
                color = MaterialTheme.colorScheme.onSurface,
                textAlign = TextAlign.Center,
            )

            description?.let { detail ->
                Text(
                    text = detail,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                )
            }
        }
    }
}
