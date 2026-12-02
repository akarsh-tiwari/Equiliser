package com.equiliser.dsp.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

val AmoledPitchBlack = Color(0xFF000000)
val AmoledCardSurface = Color(0xFF090D11)
val AmoledElevatedSurface = Color(0xFF10161D)
val AmoledBorderSubtle = Color(0xFF1B2632)
val AccentCyan = Color(0xFF00E5FF)
val AccentEmerald = Color(0xFF00E676)
val AccentAmber = Color(0xFFFFB300)
val AccentCoralRed = Color(0xFFFF5252)
val TextPrimary = Color(0xFFF2F7FA)
val TextSecondary = Color(0xFF8EA0B2)
val TextMuted = Color(0xFF536577)

private val PitchBlackColorScheme = darkColorScheme(
    primary = AccentCyan,
    onPrimary = Color(0xFF001F24),
    primaryContainer = Color(0xFF003640),
    onPrimaryContainer = AccentCyan,
    secondary = AccentEmerald,
    onSecondary = Color(0xFF00210E),
    secondaryContainer = Color(0xFF05331C),
    onSecondaryContainer = AccentEmerald,
    tertiary = AccentAmber,
    background = AmoledPitchBlack,
    onBackground = TextPrimary,
    surface = AmoledPitchBlack,
    onSurface = TextPrimary,
    surfaceVariant = AmoledCardSurface,
    onSurfaceVariant = TextSecondary,
    outline = AmoledBorderSubtle,
    error = AccentCoralRed
)

private val EquiliserTypography = Typography(
    titleLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 20.sp,
        letterSpacing = (-0.3).sp
    ),
    titleMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp
    ),
    bodyMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp
    ),
    labelMedium = TextStyle(
        fontFamily = FontFamily.Monospace,
        fontWeight = FontWeight.Medium,
        fontSize = 11.sp
    ),
    labelSmall = TextStyle(
        fontFamily = FontFamily.Monospace,
        fontWeight = FontWeight.Medium,
        fontSize = 10.sp
    )
)

@Composable
fun EquiliserTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = PitchBlackColorScheme,
        typography = EquiliserTypography,
        content = content
    )
}
