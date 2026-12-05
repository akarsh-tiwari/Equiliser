package com.equiliser.dsp.ui.components

import android.view.View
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
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.equiliser.dsp.model.ActiveSessionInfo
import com.equiliser.dsp.model.AutoEqHeadphoneProfile
import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.ui.theme.AccentAmber
import com.equiliser.dsp.ui.theme.AppIcons
import com.equiliser.dsp.ui.theme.LocalEquiliserTokens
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
    activeAutoEqProfile: AutoEqHeadphoneProfile?,
    binaural3dEnabled: Boolean,
    binauralRoomSizePercent: Float,
    binauralSurroundIntensityPercent: Float,
    subBassPunchPercent: Float,
    fidelityEnhancerPercent: Float,
    nightModeEnabled: Boolean,
    orbit3dEnabled: Boolean,
    orbit3dSpeedHz: Float,
    orbit3dDepthPercent: Float,
    stereoBalance: Float,
    attachGlobalMix: Boolean,
    permanentBackgroundMode: Boolean,
    ultraLowBatteryMode: Boolean,
    callClarityEnabled: Boolean,
    isCallActive: Boolean,
    isBatteryUnrestricted: Boolean,
    activeSessions: List<ActiveSessionInfo>,
    engineStatus: String,
    onOpenAutoEqPicker: () -> Unit,
    onClearAutoEq: () -> Unit,
    onBinaural3dEnabledChange: (Boolean) -> Unit,
    onBinauralRoomSizeChange: (Float) -> Unit,
    onBinauralSurroundIntensityChange: (Float) -> Unit,
    onSubBassPunchChange: (Float) -> Unit,
    onFidelityEnhancerChange: (Float) -> Unit,
    onNightModeChange: (Boolean) -> Unit,
    onPreampChange: (Float) -> Unit,
    onAutoPreampChange: (Boolean) -> Unit,
    onLimiterChange: (Boolean) -> Unit,
    onMbcChange: (Boolean) -> Unit,
    onBassBoostChange: (Float) -> Unit,
    onVirtualizerChange: (Float) -> Unit,
    onOrbit3dEnabledChange: (Boolean) -> Unit,
    onOrbit3dSpeedChange: (Float) -> Unit,
    onOrbit3dDepthChange: (Float) -> Unit,
    onStereoBalanceChange: (Float) -> Unit,
    onAttachGlobalMixChange: (Boolean) -> Unit,
    onPermanentBackgroundChange: (Boolean) -> Unit,
    onUltraLowBatteryChange: (Boolean) -> Unit,
    onCallClarityChange: (Boolean) -> Unit,
    onRequestBatteryWhitelist: () -> Unit,
    onUiTap: (View?) -> Unit = {},
    modifier: Modifier = Modifier
) {
    val tokens = LocalEquiliserTokens.current
    val view = LocalView.current

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // AutoEQ Headphone Calibration Card
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(
                1.dp,
                if (activeAutoEqProfile != null) AccentAmber.copy(alpha = 0.6f) else tokens.borderSubtle
            )
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = AppIcons.Headphones,
                            contentDescription = null,
                            tint = if (activeAutoEqProfile != null) AccentAmber else tokens.accentPrimary,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "AUTOEQ HEADPHONE CALIBRATION",
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    if (activeAutoEqProfile != null) {
                        TextButton(onClick = {
                            onUiTap(view)
                            onClearAutoEq()
                        }) {
                            Text(
                                text = "Clear",
                                style = MaterialTheme.typography.labelSmall,
                                color = tokens.textSecondary
                            )
                        }
                    }
                }

                Text(
                    text = if (activeAutoEqProfile != null) {
                        "${activeAutoEqProfile.brand} ${activeAutoEqProfile.model} (${activeAutoEqProfile.category} • Preamp ${String.format(Locale.US, "%+.1f dB", activeAutoEqProfile.preampDb)})"
                    } else {
                        "Uncalibrated (Bypass) — Pick your headphone/TWS model to apply Harman-target calibration in series before user EQ"
                    },
                    style = MaterialTheme.typography.labelSmall,
                    color = if (activeAutoEqProfile != null) AccentAmber else tokens.textMuted
                )

                Spacer(modifier = Modifier.height(10.dp))

                OutlinedButton(
                    onClick = {
                        onUiTap(view)
                        onOpenAutoEqPicker()
                    },
                    modifier = Modifier.fillMaxWidth(),
                    border = BorderStroke(1.dp, tokens.accentPrimary.copy(alpha = 0.65f)),
                    shape = RoundedCornerShape(10.dp)
                ) {
                    Icon(
                        imageVector = AppIcons.Headphones,
                        contentDescription = null,
                        tint = tokens.accentPrimary,
                        modifier = Modifier.size(16.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = if (activeAutoEqProfile != null) {
                            "Change Headphone Model (32 Profiles)"
                        } else {
                            "Select Headphone / Earbud Model (32 Profiles)"
                        },
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.accentPrimary,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }

        // Spatial 3D Surround, Harmonic Suite & Night Mode Card
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, tokens.borderSubtle)
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = AppIcons.GraphicEq,
                        contentDescription = null,
                        tint = tokens.accentPrimary,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "3D BINAURAL SURROUND & HARMONIC SUITE",
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.textPrimary,
                        fontWeight = FontWeight.Bold
                    )
                }

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "3D Binaural Virtual Surround",
                    subtitle = "HRTF pinna contour, room early-reflection warmth & stereo soundstage expansion",
                    checked = binaural3dEnabled,
                    onCheckedChange = {
                        onUiTap(view)
                        onBinaural3dEnabledChange(it)
                    },
                    accent = tokens.accentPrimary
                )

                if (binaural3dEnabled) {
                    Spacer(modifier = Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text("Room Acoustics Size", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                        Text("${binauralRoomSizePercent.roundToInt()}%", style = MaterialTheme.typography.labelMedium, color = tokens.accentPrimary)
                    }
                    Slider(
                        value = binauralRoomSizePercent,
                        onValueChange = onBinauralRoomSizeChange,
                        valueRange = 0f..100f,
                        colors = SliderDefaults.colors(
                            thumbColor = tokens.accentPrimary,
                            activeTrackColor = tokens.accentPrimary,
                            inactiveTrackColor = tokens.borderSubtle
                        )
                    )

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text("Surround Stage Intensity", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                        Text("${binauralSurroundIntensityPercent.roundToInt()}%", style = MaterialTheme.typography.labelMedium, color = tokens.accentSecondary)
                    }
                    Slider(
                        value = binauralSurroundIntensityPercent,
                        onValueChange = onBinauralSurroundIntensityChange,
                        valueRange = 0f..100f,
                        colors = SliderDefaults.colors(
                            thumbColor = tokens.accentSecondary,
                            activeTrackColor = tokens.accentSecondary,
                            inactiveTrackColor = tokens.borderSubtle
                        )
                    )
                }

                Spacer(modifier = Modifier.height(6.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("Psychoacoustic Sub-Bass Punch", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                    Text("${subBassPunchPercent.roundToInt()}%", style = MaterialTheme.typography.labelMedium, color = tokens.accentPrimary)
                }
                Slider(
                    value = subBassPunchPercent,
                    onValueChange = onSubBassPunchChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = tokens.accentPrimary,
                        activeTrackColor = tokens.accentPrimary,
                        inactiveTrackColor = tokens.borderSubtle
                    )
                )

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("Fidelity Harmonic Exciter", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                    Text("${fidelityEnhancerPercent.roundToInt()}%", style = MaterialTheme.typography.labelMedium, color = tokens.accentSecondary)
                }
                Slider(
                    value = fidelityEnhancerPercent,
                    onValueChange = onFidelityEnhancerChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = tokens.accentSecondary,
                        activeTrackColor = tokens.accentSecondary,
                        inactiveTrackColor = tokens.borderSubtle
                    )
                )

                Spacer(modifier = Modifier.height(6.dp))

                ToggleSettingRow(
                    title = "Night Mode (Soft-Knee Dialogue Compressor)",
                    subtitle = "4:1 soft-knee compression at -24 dBFS tames loud transients while lifting quiet speech",
                    checked = nightModeEnabled,
                    onCheckedChange = {
                        onUiTap(view)
                        onNightModeChange(it)
                    },
                    accent = tokens.accentSecondary
                )
            }
        }

        // Anti-Clipping Preamp, 4-Band MBC & Lookahead Limiter
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, tokens.borderSubtle)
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
                            tint = tokens.accentSecondary,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "ANTI-CLIPPING PREAMP, MBC & LIMITER",
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    TextButton(onClick = { onPreampChange(0f) }) {
                        Text(
                            text = "Reset 0 dB",
                            style = MaterialTheme.typography.labelSmall,
                            color = tokens.textSecondary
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
                        color = tokens.textSecondary
                    )
                    Text(
                        text = String.format(Locale.US, "Net Input Gain: %+.1f dB", effectivePreampDb),
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.accentSecondary,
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
                        thumbColor = tokens.accentSecondary,
                        activeTrackColor = tokens.accentSecondary,
                        inactiveTrackColor = tokens.borderSubtle
                    )
                )

                ToggleSettingRow(
                    title = "Auto-Preamp Headroom Compensation",
                    subtitle = "Automatically lowers input gain by maximum boosted band to prevent digital clipping",
                    checked = autoPreamp,
                    onCheckedChange = onAutoPreampChange,
                    accent = tokens.accentSecondary
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "4-Band Studio Multi-Band Compressor",
                    subtitle = "Tightens sub-bass (< 120 Hz) transients & preserves vocal clarity across 4 stereo bands",
                    checked = mbcEnabled,
                    onCheckedChange = onMbcChange,
                    accent = tokens.accentPrimary
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Studio Lookahead Limiter (-0.1 dBFS)",
                    subtitle = "5 ms lookahead window • Fast 1 ms attack • Smooth 60 ms release • 10:1 ceiling",
                    checked = limiterEnabled,
                    onCheckedChange = onLimiterChange,
                    accent = tokens.accentSecondary
                )
            }
        }

        // Sub-Bass Shelf, Stereo Widener & 8D Orbit
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, tokens.borderSubtle)
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = AppIcons.Tune,
                        contentDescription = null,
                        tint = tokens.accentPrimary,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "SUB-BASS SHELF, STEREO STAGE & 8D ORBIT",
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.textPrimary,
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
                        color = tokens.textPrimary
                    )
                    Text(
                        text = String.format(
                            Locale.US,
                            "%d%% (+%.1f dB)",
                            bassBoostPercent.roundToInt(),
                            (bassBoostPercent / 100f) * 7.5f
                        ),
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.accentPrimary
                    )
                }
                Slider(
                    value = bassBoostPercent,
                    onValueChange = onBassBoostChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = tokens.accentPrimary,
                        activeTrackColor = tokens.accentPrimary,
                        inactiveTrackColor = tokens.borderSubtle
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
                        color = tokens.textPrimary
                    )
                    Text(
                        text = "${virtualizerPercent.roundToInt()}%",
                        style = MaterialTheme.typography.labelMedium,
                        color = tokens.accentSecondary
                    )
                }
                Slider(
                    value = virtualizerPercent,
                    onValueChange = onVirtualizerChange,
                    valueRange = 0f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = tokens.accentSecondary,
                        activeTrackColor = tokens.accentSecondary,
                        inactiveTrackColor = tokens.borderSubtle
                    )
                )

                Spacer(modifier = Modifier.height(6.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "8D / 3D Ear-to-Ear Orbit Audio",
                            style = MaterialTheme.typography.bodyMedium,
                            color = if (orbit3dEnabled) tokens.accentPrimary else tokens.textPrimary,
                            fontWeight = FontWeight.SemiBold
                        )
                        Text(
                            text = "Rotates sound smoothly Left to Right on speakers, earphones & wired audio",
                            style = MaterialTheme.typography.labelSmall,
                            color = tokens.textSecondary
                        )
                    }
                    Switch(
                        checked = orbit3dEnabled,
                        onCheckedChange = {
                            onUiTap(view)
                            onOrbit3dEnabledChange(it)
                        },
                        colors = SwitchDefaults.colors(
                            checkedThumbColor = if (tokens.isLight) Color.White else Color.Black,
                            checkedTrackColor = tokens.accentPrimary,
                            uncheckedThumbColor = tokens.textSecondary,
                            uncheckedTrackColor = tokens.elevatedSurface,
                            uncheckedBorderColor = tokens.borderSubtle
                        )
                    )
                }

                if (orbit3dEnabled) {
                    Spacer(modifier = Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text("3D Orbit Speed", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                        Text(
                            text = String.format(Locale.US, "%.2f Hz (%.1fs/spin)", orbit3dSpeedHz, 1f / orbit3dSpeedHz.coerceAtLeast(0.05f)),
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.accentPrimary
                        )
                    }
                    Slider(
                        value = orbit3dSpeedHz,
                        onValueChange = onOrbit3dSpeedChange,
                        valueRange = 0.05f..0.50f,
                        colors = SliderDefaults.colors(
                            thumbColor = tokens.accentPrimary,
                            activeTrackColor = tokens.accentPrimary,
                            inactiveTrackColor = tokens.borderSubtle
                        )
                    )

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text("3D Orbit Depth / Sweep", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                        Text("${orbit3dDepthPercent.roundToInt()}%", style = MaterialTheme.typography.labelMedium, color = tokens.accentSecondary)
                    }
                    Slider(
                        value = orbit3dDepthPercent,
                        onValueChange = onOrbit3dDepthChange,
                        valueRange = 15f..100f,
                        colors = SliderDefaults.colors(
                            thumbColor = tokens.accentSecondary,
                            activeTrackColor = tokens.accentSecondary,
                            inactiveTrackColor = tokens.borderSubtle
                        )
                    )
                }

                Spacer(modifier = Modifier.height(4.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("L / R Ear Balance", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                    val balLabel = when {
                        stereoBalance < -2f -> "Left ${(-stereoBalance).roundToInt()}%"
                        stereoBalance > 2f -> "Right ${stereoBalance.roundToInt()}%"
                        else -> "Center"
                    }
                    Text(balLabel, style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
                }
                Slider(
                    value = stereoBalance,
                    onValueChange = onStereoBalanceChange,
                    valueRange = -100f..100f,
                    colors = SliderDefaults.colors(
                        thumbColor = tokens.accentPrimary,
                        activeTrackColor = tokens.accentPrimary,
                        inactiveTrackColor = tokens.borderSubtle
                    )
                )
            }
        }

        // Call Clarity & Voice Communication DSP Card
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(
                width = 1.dp,
                color = if (isCallActive) tokens.accentSecondary else tokens.borderSubtle
            )
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = AppIcons.Call,
                            contentDescription = null,
                            tint = if (callClarityEnabled) tokens.accentSecondary else tokens.accentPrimary,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "CALL CLARITY & VOICE DSP",
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    Text(
                        text = when {
                            isCallActive && callClarityEnabled -> "ACTIVE IN CALL"
                            callClarityEnabled -> "ARMED • AUTO"
                            else -> "OFF"
                        },
                        style = MaterialTheme.typography.labelSmall,
                        color = if (isCallActive && callClarityEnabled) Color(0xFF00E676) else if (callClarityEnabled) tokens.accentSecondary else tokens.textMuted,
                        fontWeight = FontWeight.Bold
                    )
                }

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Call Clarity & Voice Boost Mode",
                    subtitle = "Detects cellular & VoIP calls, cuts rumble <150 Hz, boosts speech 1–4 kHz with gentle MBC + limiter, and restores music preset cleanly after call",
                    checked = callClarityEnabled,
                    onCheckedChange = {
                        onUiTap(view)
                        onCallClarityChange(it)
                    },
                    accent = tokens.accentSecondary
                )
            }
        }

        // Silent Background Persistence & Idle Suspend Card
        Surface(
            modifier = Modifier.fillMaxWidth(),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, tokens.borderSubtle)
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
                            tint = tokens.accentPrimary,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "SILENT BACKGROUND & ULTRA-LOW BATTERY",
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    Text(
                        text = when {
                            permanentBackgroundMode && ultraLowBatteryMode -> "SILENT • 0% IDLE"
                            permanentBackgroundMode -> "SILENT BG ON"
                            else -> "STOP ON SWIPE"
                        },
                        style = MaterialTheme.typography.labelSmall,
                        color = if (permanentBackgroundMode) tokens.accentSecondary else tokens.accentPrimary,
                        fontWeight = FontWeight.Bold
                    )
                }

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Keep EQ Active After Closing from Recents",
                    subtitle = if (permanentBackgroundMode) {
                        "ON: Silently keeps DynamicsProcessing attached in background with 0 status bar/shade notifications"
                    } else {
                        "OFF: Removing Equiliser from Recents stops DSP engine • Zero notifications"
                    },
                    checked = permanentBackgroundMode,
                    onCheckedChange = {
                        onUiTap(view)
                        onPermanentBackgroundChange(it)
                    },
                    accent = tokens.accentSecondary
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Ultra-Low Battery Idle Suspend (0.0%)",
                    subtitle = "Event-driven AudioPlaybackCallback instantly suspends DSP, visualizers & edge overlays when audio pauses",
                    checked = ultraLowBatteryMode,
                    onCheckedChange = {
                        onUiTap(view)
                        onUltraLowBatteryChange(it)
                    },
                    accent = tokens.accentSecondary
                )

                Spacer(modifier = Modifier.height(8.dp))

                ToggleSettingRow(
                    title = "Global Output Mix (Session ID 0)",
                    subtitle = "Processes system media players alongside private player sessions",
                    checked = attachGlobalMix,
                    onCheckedChange = {
                        onUiTap(view)
                        onAttachGlobalMixChange(it)
                    },
                    accent = tokens.accentPrimary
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
                                    text = "Grant Unrestricted Background Permission",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = AccentAmber,
                                    fontWeight = FontWeight.SemiBold
                                )
                                Text(
                                    text = "Allow unrestricted background usage so silent persistent DSP stays alive across Doze",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = Color(0xFFE0C890)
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
                        color = tokens.textMuted
                    )
                    Text(
                        text = engineStatus,
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.accentSecondary
                    )
                }
                Spacer(modifier = Modifier.height(6.dp))

                if (activeSessions.isEmpty()) {
                    Text(
                        text = if (ultraLowBatteryMode) {
                            "Idle sleep active (0.0% DSP draw until playback starts)"
                        } else {
                            "No active DSP sessions attached right now."
                        },
                        style = MaterialTheme.typography.bodyMedium,
                        color = tokens.textMuted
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
                                        color = tokens.elevatedSurface,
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
                                    color = if (session.isGlobalMix) tokens.accentPrimary else tokens.accentSecondary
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
    val tokens = LocalEquiliserTokens.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 10.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.textPrimary,
                fontWeight = FontWeight.Medium
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.labelSmall,
                color = tokens.textMuted
            )
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = if (tokens.isLight) Color.White else Color.Black,
                checkedTrackColor = accent,
                uncheckedThumbColor = tokens.textSecondary,
                uncheckedTrackColor = tokens.elevatedSurface,
                uncheckedBorderColor = tokens.borderSubtle
            )
        )
    }
}
