package com.equiliser.dsp.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.equiliser.dsp.model.ActiveSessionInfo
import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.ui.theme.AccentAmber
import com.equiliser.dsp.ui.theme.AccentCyan
import com.equiliser.dsp.ui.theme.AccentEmerald
import com.equiliser.dsp.ui.theme.AmoledBorderSubtle
import com.equiliser.dsp.ui.theme.AmoledCardSurface
import com.equiliser.dsp.ui.theme.AmoledElevatedSurface
import com.equiliser.dsp.ui.theme.AppIcons
import com.equiliser.dsp.ui.theme.TextMuted
import com.equiliser.dsp.ui.theme.TextPrimary
import com.equiliser.dsp.ui.theme.TextSecondary
import java.util.Locale
import kotlin.math.roundToInt

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun DynamicsAndSpatialSection(
    preampDb: Float,
    effectivePreampDb: Float,
    autoPreamp: Boolean,
    limiterEnabled: Boolean,
    mbcEnabled: Boolean,
    bassBoostPercent: Float,
    virtualizerPercent: Float,
    attachGlobalMix: Boolean,
    permanentBackgroundMode: Boolean,
    isBatteryUnrestricted: Boolean,
    activeSessions: List<ActiveSessionInfo>,
    engineStatus: String,
    onPreampChange: (Float) -> Unit,
    onAutoPreampChange: (Boolean) -> Unit,
    onLimiterChange: (Boolean) -> Unit,
    onMbcChange: (Boolean) -> Unit,
    onBassBoostChange: (Float) -> Unit,
    onVirtualizerChange: (Float) -> Unit,
    onAttachGlobalMixChange: (Boolean) -> Unit,
    onPermanentBackgroundChange: (Boolean) -> Unit,
    onRequestBatteryWhitelist: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // 1. Anti-Clipping Preamp, 4-Band MBC & Brickwall Limiter
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = AmoledCardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, AmoledBorderSubtle)
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = AppIcons.Shield,
                            contentDescription = null,
                            tint = AccentEmerald,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "ANTI-CLIPPING PREAMP, MBC & LIMITER",
                            style = MaterialTheme.typography.labelMedium,
                            color = TextPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    TextButton(onClick = { onPreampChange(0f) }) {
                        Text(
                            text = "Reset 0 dB",
                            style = MaterialTheme.typography.labelSmall,
                            color = TextSecondary
                        )
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = String.format(Locale.US, "Manual Trim: %+.1f dB", preampDb),
                        style = MaterialTheme.typography.bodyMedium,
                        color = TextSecondary
                    )
                    Text(
                        text = String.format(Locale.US, "Net Input Gain: %+.1f dB", effectivePreampDb),
                        style = MaterialTheme.typography.labelMedium,
                        color = AccentEmerald,
                        fontWeight = FontWeight.Bold
                    )
                }

                Slider(
                    value = preampDb,
                    onValueChange = { raw ->
                        val snapped = ((raw * 10f).roundToInt()) / 10f
                        onPreampChange(snapped)
                    },
                    valueRange = DspConstants.MIN_PREAMP_DB..DspConstants.MAX_PREAMP_DB,
                    colors = SliderDefaults.colors(
                        thumbColor = AccentEmerald,
                        activeTrackColor = AccentEmerald,
                        inactiveTrackColor = AmoledBorderSubtle
                    )
                )

                ToggleSettingRow(
                    title = "Auto-Preamp Headroom Compensation",
                    subtitle = "Automatically lowers input gain by maximum boosted band to prevent digital clipping",
                    checked = autoPreamp,
                    onCheckedChange = onAutoPreampChange,
                    accent = AccentEmerald
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "4-Band Studio Multi-Band Compressor",
                    subtitle = "Tightens sub-bass (< 120 Hz) transients & preserves vocal clarity across 4 stereo bands",
                    checked = mbcEnabled,
                    onCheckedChange = onMbcChange,
                    accent = AccentCyan
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Brickwall Peak Limiter (-0.1 dBFS)",
                    subtitle = "Fast 1 ms attack • Smooth 60 ms release • 10:1 punchy distortion-free ceiling",
                    checked = limiterEnabled,
                    onCheckedChange = onLimiterChange,
                    accent = AccentEmerald
                )
            }
        }

        // 2. Sub-Bass Shelf & Stereo Widener
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = AmoledCardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, AmoledBorderSubtle)
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = AppIcons.GraphicEq,
                        contentDescription = null,
                        tint = AccentCyan,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "SUB-BASS SHELF & STEREO SOUNDSTAGE",
                        style = MaterialTheme.typography.labelMedium,
                        color = TextPrimary,
                        fontWeight = FontWeight.Bold
                    )
                }

                Spacer(modifier = Modifier.height(10.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(
                        text = "Sub-Bass Low-Shelf (< 90 Hz)",
                        style = MaterialTheme.typography.bodyMedium,
                        color = TextPrimary
                    )
                    Text(
                        text = String.format(
                            Locale.US,
                            "%d%% (+%.1f dB)",
                            bassBoostPercent.roundToInt(),
                            (bassBoostPercent / 100f) * 7.5f
                        ),
                        style = MaterialTheme.typography.labelMedium,
                        color = AccentCyan
                    )
                }
                Slider(
                    value = bassBoostPercent,
                    onValueChange = onBassBoostChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = AccentCyan,
                        activeTrackColor = AccentCyan,
                        inactiveTrackColor = AmoledBorderSubtle
                    )
                )

                Spacer(modifier = Modifier.height(4.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(
                        text = "Virtualizer / Stereo Widener",
                        style = MaterialTheme.typography.bodyMedium,
                        color = TextPrimary
                    )
                    Text(
                        text = "${virtualizerPercent.roundToInt()}%",
                        style = MaterialTheme.typography.labelMedium,
                        color = AccentEmerald
                    )
                }
                Slider(
                    value = virtualizerPercent,
                    onValueChange = onVirtualizerChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = AccentEmerald,
                        activeTrackColor = AccentEmerald,
                        inactiveTrackColor = AmoledBorderSubtle
                    )
                )
            }
        }

        // 3. Background Lifecycle & Opt-In Permanent Background Mode
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = AmoledCardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, AmoledBorderSubtle)
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = AppIcons.VisibilityOff,
                            contentDescription = null,
                            tint = AccentCyan,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "BACKGROUND LIFECYCLE & ZERO-NOTIF MODE",
                            style = MaterialTheme.typography.labelMedium,
                            color = TextPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    Text(
                        text = if (permanentBackgroundMode) "PERMANENT 24/7" else "STOP ON SWIPE",
                        style = MaterialTheme.typography.labelSmall,
                        color = if (permanentBackgroundMode) AccentEmerald else AccentCyan,
                        fontWeight = FontWeight.Bold
                    )
                }

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Permanent Background Mode",
                    subtitle = if (permanentBackgroundMode) {
                        "ON: Keeps DSP running 24/7 even after removing Equiliser from Recents"
                    } else {
                        "OFF: Zero notifications • Removing Equiliser from Recents completely stops app & DSP"
                    },
                    checked = permanentBackgroundMode,
                    onCheckedChange = onPermanentBackgroundChange,
                    accent = AccentEmerald
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Global Output Mix (Session ID 0)",
                    subtitle = "Processes YouTube, JioHotstar, Chrome & system media alongside private player sessions",
                    checked = attachGlobalMix,
                    onCheckedChange = onAttachGlobalMixChange,
                    accent = AccentCyan
                )

                if (permanentBackgroundMode && !isBatteryUnrestricted) {
                    Spacer(modifier = Modifier.height(10.dp))
                    Surface(
                        modifier = Modifier.fillMaxWidth(),
                        color = Color(0xFF141005),
                        shape = RoundedCornerShape(12.dp),
                        border = BorderStroke(1.dp, AccentAmber.copy(alpha = 0.55f))
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(10.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                Text(
                                    text = "Grant Permanent Background Permission",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = AccentAmber,
                                    fontWeight = FontWeight.SemiBold
                                )
                                Text(
                                    text = "Allow unrestricted background battery usage on Moto G82 so 24/7 DSP stays alive",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = TextSecondary
                                )
                            }
                            Button(
                                onClick = onRequestBatteryWhitelist,
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = AccentAmber,
                                    contentColor = Color.Black
                                ),
                                shape = RoundedCornerShape(8.dp)
                            ) {
                                Icon(AppIcons.Bolt, contentDescription = null, modifier = Modifier.size(14.dp))
                                Spacer(modifier = Modifier.width(3.dp))
                                Text("Allow", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(10.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(
                        text = "ACTIVE ATTACHED AUDIO STREAMS (${activeSessions.size})",
                        style = MaterialTheme.typography.labelSmall,
                        color = TextMuted
                    )
                    Text(
                        text = engineStatus,
                        style = MaterialTheme.typography.labelSmall,
                        color = AccentEmerald
                    )
                }
                Spacer(modifier = Modifier.height(6.dp))

                if (activeSessions.isEmpty()) {
                    Text(
                        text = "No active DSP sessions attached right now.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = TextMuted
                    )
                } else {
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        activeSessions.forEach { session ->
                            Box(
                                modifier = Modifier
                                    .background(
                                        color = AmoledElevatedSurface,
                                        shape = RoundedCornerShape(8.dp)
                                    )
                                    .padding(horizontal = 9.dp, vertical = 5.dp)
                            ) {
                                Text(
                                    text = if (session.isGlobalMix) {
                                        "Session 0 • System Global Mix"
                                    } else {
                                        "Session ${session.sessionId} • ${session.packageName}"
                                    },
                                    style = MaterialTheme.typography.labelSmall,
                                    color = if (session.isGlobalMix) AccentCyan else AccentEmerald
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ToggleSettingRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    accent: Color
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 10.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyMedium,
                color = TextPrimary,
                fontWeight = FontWeight.Medium
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.labelSmall,
                color = TextMuted
            )
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color.Black,
                checkedTrackColor = accent,
                uncheckedThumbColor = TextSecondary,
                uncheckedTrackColor = AmoledElevatedSurface,
                uncheckedBorderColor = AmoledBorderSubtle
            )
        )
    }
}
