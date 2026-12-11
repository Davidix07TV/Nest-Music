package com.nestmusic.music.ui.theme

import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import com.nestmusic.music.R

val bbhBartle = FontFamily(
    Font(R.font.bbh_bartle_regular, FontWeight.Normal),
)

/**
 * SF Pro Display family used across the Apple Music / Liquid Glass UI.
 */
val SFProDisplayFamily = FontFamily(
    Font(R.font.sf_pro_display_regular, FontWeight.Normal),
    Font(R.font.sf_pro_display_medium, FontWeight.Medium),
    Font(R.font.sf_pro_display_semibold, FontWeight.SemiBold),
    Font(R.font.sf_pro_display_bold, FontWeight.Bold),
    Font(R.font.sf_pro_display_heavy, FontWeight.ExtraBold),
    Font(R.font.sf_pro_display_heavy, FontWeight.Black),
)

private fun outfit(weight: FontWeight) = Font(
    R.font.outfit_wght,
    weight = weight,
    variationSettings = FontVariation.Settings(FontVariation.weight(weight.weight)),
)

/**
 * Outfit, the interface voice of Nest Music.
 *
 * Outfit is a variable font already shipped in the repository (`res/font/outfit_wght.ttf`). It is
 * geometric and slightly warm, which keeps small labels legible on true black without shouting.
 * SF Pro Display stays the original Apple Music player family; the redesigned interface and
 * Wrapped use Outfit.
 */
val OutfitFamily = FontFamily(
    outfit(FontWeight.Light),
    outfit(FontWeight.Normal),
    outfit(FontWeight.Medium),
    outfit(FontWeight.SemiBold),
    outfit(FontWeight.Bold),
    outfit(FontWeight.ExtraBold),
)
