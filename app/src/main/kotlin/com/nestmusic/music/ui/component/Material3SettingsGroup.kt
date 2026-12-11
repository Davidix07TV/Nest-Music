/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.component

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nestmusic.music.ui.theme.LocalOriginalPlayerAppearance
import com.nestmusic.music.ui.theme.NestCorners
import com.nestmusic.music.ui.theme.useNestUi

/**
 * A Material 3 Expressive style settings group component
 * @param title The title of the settings group
 * @param items List of settings items to display
 */
@Composable
fun Material3SettingsGroup(
    title: String? = null,
    items: List<Material3SettingsItem>,
    useLowContrast: Boolean = false
) {
    val nestUi = useNestUi()
    val original = LocalOriginalPlayerAppearance.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
    ) {
        // Section title
        title?.let {
            Text(
                text = if (nestUi) it.uppercase() else it,
                style = if (nestUi) {
                    if (original) MaterialTheme.typography.labelMedium.copy(letterSpacing = 1.3.sp)
                    else MaterialTheme.typography.labelSmall.copy(letterSpacing = 1.2.sp)
                } else {
                    MaterialTheme.typography.labelLarge
                },
                color = if (nestUi) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.primary,
                modifier = Modifier.padding(
                    top = if (nestUi && !original) 4.dp else 8.dp,
                    bottom = 8.dp,
                    start = if (nestUi) { if (original) 6.dp else 2.dp } else 0.dp,
                ),
            )
        }

        // Settings items. One flat surface per group, hairlines between rows: no card per row, so
        // a long screen of switches reads as a list to scan, not as a stack of identical boxes.
        Column(
            modifier = if (nestUi && !original) {
                // Callers already inset the screen, so the group only adds its own surface.
                Modifier
                    .fillMaxWidth()
                    .clip(NestCorners.cardShape())
                    .background(MaterialTheme.colorScheme.surfaceContainerLow)
            } else {
                Modifier.fillMaxWidth()
            },
            verticalArrangement = Arrangement.spacedBy(if (nestUi && !original) 0.dp else 4.dp),
        ) {
            items.forEachIndexed { index, item ->
                if (nestUi && !original) {
                    // Flat row inside the group surface, separated by a 1dp hairline.
                    Column(modifier = Modifier.fillMaxWidth()) {
                        Material3SettingsItemRow(item = item)
                        if (index != items.lastIndex) {
                            // Inset divider: starts at the text column, not at the card edge, so the
                            // row icons keep one uninterrupted vertical rhythm.
                            HorizontalDivider(
                                color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f),
                                thickness = Dp.Hairline,
                                modifier = Modifier.padding(start = 56.dp),
                            )
                        }
                    }
                } else {
                    val corner = if (nestUi) 28.dp else 24.dp
                    val shape = when {
                        items.size == 1 -> RoundedCornerShape(corner)
                        index == 0 -> RoundedCornerShape(topStart = corner, topEnd = corner, bottomStart = 6.dp, bottomEnd = 6.dp)
                        index == items.size - 1 -> RoundedCornerShape(topStart = 6.dp, topEnd = 6.dp, bottomStart = corner, bottomEnd = corner)
                        else -> RoundedCornerShape(6.dp)
                    }
                    Card(
                        modifier = Modifier
                            .fillMaxWidth()
                            .animateContentSize(),
                        shape = shape,
                        colors = CardDefaults.cardColors(
                            containerColor = if (!useLowContrast) {
                                MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.3f)
                            } else {
                                MaterialTheme.colorScheme.surfaceContainerLow
                            }
                        ),
                        elevation = CardDefaults.cardElevation(defaultElevation = 0.dp)
                    ) {
                        Material3SettingsItemRow(item = item)
                    }
                }
            }
        }
    }
}

/**
 * Glyph colour for a settings row: neutral in the Nest look, accent-tinted in the classic one, and
 * faded when the row is disabled so the disabled state stays readable without relying on alpha
 * contrast alone.
 */
@Composable
private fun settingsIconTint(nestUi: Boolean, enabled: Boolean, highlighted: Boolean): Color {
    val scheme = MaterialTheme.colorScheme
    return when {
        !enabled -> scheme.onSurface.copy(alpha = 0.38f)
        highlighted -> scheme.primary
        nestUi -> scheme.onSurfaceVariant
        else -> scheme.primary.copy(alpha = 0.9f)
    }
}

/**
 * Individual settings item row with Material 3 styling
 */
@Composable
private fun Material3SettingsItemRow(
    item: Material3SettingsItem
) {
    val nestUi = useNestUi()
    val original = LocalOriginalPlayerAppearance.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(
                enabled = item.enabled && item.onClick != null,
                onClick = { item.onClick?.invoke() }
            )
            .padding(
                horizontal = if (nestUi && !original) 16.dp else 20.dp,
                vertical = if (nestUi && !original) 14.dp else 16.dp,
            ),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // Custom leading content or Icon with background
        if (item.leadingContent != null) {
            item.leadingContent.invoke()
            Spacer(modifier = Modifier.width(16.dp))
        } else if (item.icon != null) {
            // The glyph sits in a neutral disc: colouring every settings icon with the accent turns
            // a settings list into a wall of red dots and buries the one row that matters.
            Box(
                modifier = Modifier
                    .size(if (original) 40.dp else 36.dp)
                    .clip(if (nestUi) {
                        if (original) RoundedCornerShape(14.dp) else NestCorners.rowShape()
                    } else RoundedCornerShape(12.dp))
                    .background(
                        if (nestUi && !original) {
                            MaterialTheme.colorScheme.surfaceContainerHighest
                        } else {
                            MaterialTheme.colorScheme.primary.copy(
                                alpha = if (item.isHighlighted) 0.15f else 0.1f
                            )
                        }
                    ),
                contentAlignment = Alignment.Center
            ) {
                if (item.showBadge) {
                    BadgedBox(
                        badge = {
                            Badge(
                                containerColor = MaterialTheme.colorScheme.error
                            )
                        }
                    ) {
                        Icon(
                            painter = item.icon,
                            contentDescription = null,
                            tint = settingsIconTint(nestUi && !original, item.enabled, item.isHighlighted),
                            modifier = Modifier.size(if (nestUi && !original) 20.dp else 24.dp)
                        )
                    }
                } else {
                    Icon(
                        painter = item.icon,
                        contentDescription = null,
                        tint = settingsIconTint(nestUi && !original, item.enabled, item.isHighlighted),
                        modifier = Modifier.size(if (nestUi && !original) 20.dp else 24.dp)
                    )
                }
            }

            Spacer(modifier = Modifier.width(16.dp))
        }

        // Title and description
        Column(
            modifier = Modifier.weight(1f)
        ) {
            // Title content
            ProvideTextStyle(
                MaterialTheme.typography.titleMedium.copy(
                    color = if (!item.enabled) 
                        MaterialTheme.colorScheme.onSurface.copy(alpha = 0.38f)
                    else
                        MaterialTheme.colorScheme.onSurface
                )
            ) {
                item.title()
            }

            // Description if provided
            item.description?.let { desc ->
                Spacer(modifier = Modifier.height(2.dp))
                ProvideTextStyle(
                    MaterialTheme.typography.bodyMedium.copy(
                        color = if (!item.enabled)
                            MaterialTheme.colorScheme.onSurface.copy(alpha = 0.38f)
                        else
                            MaterialTheme.colorScheme.onSurfaceVariant
                    )
                ) {
                    desc()
                }
            }
        }

        // Trailing content
        item.trailingContent?.let { trailing ->
            Spacer(modifier = Modifier.width(8.dp))
            trailing()
        }
    }
}

/**
 * Data class for Material 3 settings item
 */
data class Material3SettingsItem(
    val icon: Painter? = null,
    val leadingContent: (@Composable () -> Unit)? = null,
    val title: @Composable () -> Unit,
    val description: (@Composable () -> Unit)? = null,
    val trailingContent: (@Composable () -> Unit)? = null,
    val showBadge: Boolean = false,
    val isHighlighted: Boolean = false,
    val enabled: Boolean = true,
    val onClick: (() -> Unit)? = null
)
