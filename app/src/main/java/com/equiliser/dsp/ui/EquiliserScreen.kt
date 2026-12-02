package com.equiliser.dsp.ui

import android.view.View
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.equiliser.dsp.audio.DolbyConflictDetector
import com.equiliser.dsp.model.EqPreset
import com.equiliser.dsp.model.OutputDeviceProfile
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.model.VisualizerFrame
import com.equiliser.dsp.overlay.EdgeLightingOverlayView
import com.equiliser.dsp.ui.components.BackgroundThemeCard
import com.equiliser.dsp.ui.components.DynamicsAndSpatialSection
import com.equiliser.dsp.ui.components.EdgeLightingCard
import com.equiliser.dsp.ui.components.EqualizerBandsSection
import com.equiliser.dsp.ui.components.FrequencyResponseGraph
import com.equiliser.dsp.ui.components.LiveVisualizerCard
import com.equiliser.dsp.ui.components.PasteAutoEqDialog
import com.equiliser.dsp.ui.components.PresetManagerSheet
import com.equiliser.dsp.ui.components.SaveOrRenamePresetDialog
import com.equiliser.dsp.ui.theme.AccentAmber
import com.equiliser.dsp.ui.theme.AppIcons
import com.equiliser.dsp.ui.theme.LocalEquiliserTokens
import com.equiliser.dsp.viewmodel.EquiliserUiState
import com.equiliser.dsp.viewmodel.EquiliserViewModel
import kotlinx.coroutines.flow.StateFlow

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EquiliserScreen(
    state: EquiliserUiState,
    bannerMessage: String?,
    viewModel: EquiliserViewModel,
    onRequestRecordAudioPermission: () -> Unit,
    onPickAutoEqTxt: () -> Unit,
    onCreateBackupJson: () -> Unit,
    onOpenBackupJson: () -> Unit
) {
    val context = LocalContext.current
    val snackbarHostState = remember { SnackbarHostState() }
    val tokens = LocalEquiliserTokens.current

    var showPresetSheet by remember { mutableStateOf(false) }
    var showSaveDialog by remember { mutableStateOf(false) }
    var renameTarget by remember { mutableStateOf<EqPreset?>(null) }
    var showPasteAutoEqDialog by remember { mutableStateOf(false) }

    LaunchedEffect(bannerMessage) {
        if (!bannerMessage.isNullOrBlank()) {
            snackbarHostState.showSnackbar(bannerMessage)
            viewModel.clearBannerMessage()
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(tokens.bgTop, tokens.bgBottom)))
    ) {
        Scaffold(
            containerColor = Color.Transparent,
            snackbarHost = { SnackbarHost(hostState = snackbarHostState) }
        ) { innerPadding ->
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(PaddingValues(bottom = innerPadding.calculateBottomPadding()))
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 14.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                // 1. Header + Silent Zero-Notif Status + Master DSP Power Switch
                HeaderBar(
                    dspEnabled = state.config.dspEnabled,
                    permanentBackgroundMode = state.config.permanentBackgroundMode,
                    outputProfile = state.connectedOutput.profile,
                    outputDeviceName = state.connectedOutput.deviceName,
                    onToggleDsp = { viewModel.setDspEnabled(!state.config.dspEnabled) }
                )

                // 2. Dolby Atmos Conflict Alert Card (Dismissible + 1-Tap Sound/Dolby Settings)
                if (state.dolbyStatus.isDetected && !state.config.dolbyAlertDismissed) {
                    DolbyConflictCard(
                        label = state.dolbyStatus.label,
                        details = state.dolbyStatus.details,
                        onOpenDolbySettings = { DolbyConflictDetector.launchDolbyOrSoundSettings(context) },
                        onDismiss = { viewModel.dismissDolbyAlert() }
                    )
                }

                // 3. 16+ Pro Audiophile Preset Selector + Output Device Auto-Switch
                PresetAndOutputCard(
                    allPresets = state.allPresets,
                    activePreset = state.activePreset,
                    isModified = state.config.isModifiedFromPreset,
                    autoDeviceSwitch = state.config.autoDeviceSwitch,
                    outputDeviceName = state.connectedOutput.deviceName,
                    onSelectPreset = { viewModel.selectPreset(it) },
                    onOpenManager = { showPresetSheet = true },
                    onQuickSave = { showSaveDialog = true },
                    onToggleAutoDevice = { viewModel.setAutoDeviceSwitch(it) }
                )

                // 3b. Custom Background Themes & Adaptive Color Picker
                BackgroundThemeCard(
                    activeTheme = state.config.backgroundTheme,
                    customBgPrimaryArgb = state.config.customBackgroundPrimaryArgb,
                    customBgSecondaryArgb = state.config.customBackgroundSecondaryArgb,
                    customBgSolidOnly = state.config.customBackgroundSolidOnly,
                    customAccentArgb = state.config.customThemeAccentArgb,
                    onSelectTheme = { viewModel.setBackgroundTheme(it) },
                    onCustomBgPrimaryChange = { viewModel.setCustomBackgroundPrimary(it) },
                    onCustomBgSecondaryChange = { viewModel.setCustomBackgroundSecondary(it) },
                    onCustomBgSolidOnlyChange = { viewModel.setCustomBackgroundSolidOnly(it) },
                    onCustomAccentChange = { viewModel.setCustomThemeAccent(it) }
                )

                // 4. Multi-Style Live Audio Visualizer (8 Modes + Sensitivity, Speed & Palettes)
                LiveVisualizerCard(
                    frameFlow = viewModel.visualizerFrame,
                    enabled = state.config.visualizerEnabled,
                    style = state.config.visualizerStyle,
                    palette = state.config.visualizerPalette,
                    sensitivity = state.config.visualizerSensitivity,
                    smoothing = state.config.visualizerSmoothing,
                    hasRecordAudioPermission = state.permissions.hasRecordAudio,
                    onToggleEnabled = { viewModel.setVisualizerEnabled(it) },
                    onSelectStyle = { viewModel.setVisualizerStyle(it) },
                    onSelectPalette = { viewModel.setVisualizerPalette(it) },
                    onSensitivityChange = { viewModel.setVisualizerSensitivity(it) },
                    onSmoothingChange = { viewModel.setVisualizerSmoothing(it) },
                    onRequestAudioPermission = onRequestRecordAudioPermission
                )

                // 5. Reactive pOLED Screen Edge Glow (In-App Zero-Notification Default + Optional Auto-Detaching Overlay)
                EdgeLightingCard(
                    enabled = state.config.edgeLightingEnabled,
                    overlayOverOtherApps = state.config.edgeOverlayOverOtherApps,
                    canDrawOverlays = state.permissions.canDrawOverlays,
                    triggerMode = state.config.edgeTriggerMode,
                    thicknessDp = state.config.edgeThicknessDp,
                    glowBlurDp = state.config.edgeGlowBlurDp,
                    opacity = state.config.edgeOpacity,
                    speed = state.config.edgeSpeed,
                    colorTheme = state.config.edgeColorTheme,
                    customColorArgb = state.config.edgeCustomColorArgb,
                    onToggleEnabled = { enabled ->
                        if (enabled && !state.permissions.hasRecordAudio) {
                            onRequestRecordAudioPermission()
                        }
                        viewModel.setEdgeLightingEnabled(context, enabled)
                    },
                    onToggleOverlayOverOtherApps = { enabled ->
                        if (enabled && !state.permissions.hasRecordAudio) {
                            onRequestRecordAudioPermission()
                        }
                        viewModel.setEdgeOverlayOverOtherApps(context, enabled)
                    },
                    onRequestOverlayPermission = { viewModel.openOverlayPermissionSettings(context) },
                    onTriggerModeChange = { viewModel.setEdgeTriggerMode(it) },
                    onThicknessChange = { viewModel.setEdgeThicknessDp(it) },
                    onGlowBlurChange = { viewModel.setEdgeGlowBlurDp(it) },
                    onOpacityChange = { viewModel.setEdgeOpacity(it) },
                    onSpeedChange = { viewModel.setEdgeSpeed(it) },
                    onColorThemeChange = { viewModel.setEdgeColorTheme(it) },
                    onCustomColorChange = { viewModel.setEdgeCustomColorArgb(it) }
                )

                // 6. Interactive Real-Time Bezier Frequency Response Graph
                FrequencyResponseGraph(
                    bands = state.config.bands,
                    bassBoostPercent = state.config.bassBoostPercent,
                    effectivePreampDb = state.effectivePreampDb,
                    netOutputPeakDb = state.netOutputPeakDb,
                    limiterEnabled = state.config.limiterEnabled,
                    dspEnabled = state.config.dspEnabled,
                    stageMode = state.config.stageMode,
                    selectedBandIndex = state.selectedBandIndex,
                    onSelectBand = { viewModel.selectBand(it) }
                )

                // 7. 10-Band Parametric + Graphic Equalizer Faders & Stage Routing
                EqualizerBandsSection(
                    bands = state.config.bands,
                    selectedBandIndex = state.selectedBandIndex,
                    stageMode = state.config.stageMode,
                    dspEnabled = state.config.dspEnabled,
                    onSelectBand = { viewModel.selectBand(it) },
                    onBandGainChange = { idx, db -> viewModel.setBandGain(idx, db) },
                    onBandQChange = { idx, q -> viewModel.setBandQFactor(idx, q) },
                    onStageModeChange = { mode -> viewModel.setStageMode(mode) },
                    onResetFlat = { viewModel.resetAllBandsFlat() }
                )

                // 8. Anti-Clipping Preamp, 4-Band MBC, Limiter, Bass Shelf, Stereo Widener & Background Lifecycle
                DynamicsAndSpatialSection(
                    preampDb = state.config.preampDb,
                    effectivePreampDb = state.effectivePreampDb,
                    autoPreamp = state.config.autoPreamp,
                    limiterEnabled = state.config.limiterEnabled,
                    mbcEnabled = state.config.mbcEnabled,
                    bassBoostPercent = state.config.bassBoostPercent,
                    virtualizerPercent = state.config.virtualizerPercent,
                    attachGlobalMix = state.config.attachGlobalMix,
                    permanentBackgroundMode = state.config.permanentBackgroundMode,
                    ultraLowBatteryMode = state.config.ultraLowBatteryMode,
                    isBatteryUnrestricted = state.permissions.isBatteryUnrestricted,
                    activeSessions = state.activeSessions,
                    engineStatus = state.engineStatus,
                    onPreampChange = { viewModel.setPreampDb(it) },
                    onAutoPreampChange = { viewModel.setAutoPreamp(it) },
                    onLimiterChange = { viewModel.setLimiterEnabled(it) },
                    onMbcChange = { viewModel.setMbcEnabled(it) },
                    onBassBoostChange = { viewModel.setBassBoostPercent(it) },
                    onVirtualizerChange = { viewModel.setVirtualizerPercent(it) },
                    onAttachGlobalMixChange = { viewModel.setAttachGlobalMix(it) },
                    onPermanentBackgroundChange = { viewModel.setPermanentBackgroundMode(context, it) },
                    onUltraLowBatteryChange = { viewModel.setUltraLowBatteryMode(it) },
                    onRequestBatteryWhitelist = { viewModel.requestBatteryOptimizationWhitelist(context) }
                )

                Spacer(modifier = Modifier.height(12.dp))
            }
        }

        // Zero-Notification In-App Reactive Edge Glow (no SYSTEM_ALERT_WINDOW needed!)
        if (state.config.edgeLightingEnabled) {
            InAppEdgeGlowOverlay(
                config = state.config,
                frameFlow = viewModel.visualizerFrame
            )
        }
    }

    if (showPresetSheet) {
        PresetManagerSheet(
            allPresets = state.allPresets,
            activePresetId = state.config.activePresetId,
            onDismiss = { showPresetSheet = false },
            onSelectPreset = { viewModel.selectPreset(it) },
            onOpenSaveNewDialog = { showSaveDialog = true },
            onRenamePreset = { preset -> renameTarget = preset },
            onDuplicatePreset = { id -> viewModel.duplicatePreset(id) },
            onDeletePreset = { id -> viewModel.deletePreset(id) },
            onPickAutoEqFile = {
                showPresetSheet = false
                onPickAutoEqTxt()
            },
            onOpenPasteAutoEqDialog = {
                showPresetSheet = false
                showPasteAutoEqDialog = true
            },
            onExportBackupJson = {
                showPresetSheet = false
                onCreateBackupJson()
            },
            onImportBackupJson = {
                showPresetSheet = false
                onOpenBackupJson()
            },
            onCopyGraphicEqString = { viewModel.exportActiveGraphicEqText() }
        )
    }

    if (showSaveDialog) {
        val baseName = state.activePreset?.name?.let { "$it Custom" } ?: "My Moto G82 Curve"
        SaveOrRenamePresetDialog(
            title = "Save Custom Preset",
            initialName = baseName,
            confirmText = "Save",
            onDismiss = { showSaveDialog = false },
            onConfirm = { name -> viewModel.saveAsCustomPreset(name) }
        )
    }

    renameTarget?.let { target ->
        SaveOrRenamePresetDialog(
            title = "Rename Preset",
            initialName = target.name,
            confirmText = "Rename",
            onDismiss = { renameTarget = null },
            onConfirm = { newName -> viewModel.renamePreset(target.id, newName) }
        )
    }

    if (showPasteAutoEqDialog) {
        PasteAutoEqDialog(
            onDismiss = { showPasteAutoEqDialog = false },
            onImport = { name, raw -> viewModel.importAutoEqFromText(raw, name) }
        )
    }
}

@Composable
private fun InAppEdgeGlowOverlay(
    config: PersistedDspConfig,
    frameFlow: StateFlow<VisualizerFrame>
) {
    val frame by frameFlow.collectAsStateWithLifecycle()
    AndroidView(
        factory = { ctx ->
            EdgeLightingOverlayView(ctx).apply {
                isClickable = false
                isFocusable = false
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            }
        },
        update = { view ->
            view.updateState(config, frame)
        },
        modifier = Modifier.fillMaxSize()
    )
}

@Composable
private fun HeaderBar(
    dspEnabled: Boolean,
    permanentBackgroundMode: Boolean,
    outputProfile: OutputDeviceProfile,
    outputDeviceName: String,
    onToggleDsp: () -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "EQUILISER",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary
                )
                Spacer(modifier = Modifier.width(8.dp))
                Box(
                    modifier = Modifier
                        .background(
                            color = if (dspEnabled) tokens.accentSecondary.copy(alpha = 0.16f) else tokens.elevatedSurface,
                            shape = RoundedCornerShape(50)
                        )
                        .padding(horizontal = 8.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = when {
                            !dspEnabled -> "BYPASSED"
                            permanentBackgroundMode -> "SILENT 0-NOTIF BG"
                            else -> "ZERO-NOTIF DSP ON"
                        },
                        style = MaterialTheme.typography.labelSmall,
                        color = if (dspEnabled) tokens.accentSecondary else tokens.textMuted,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
            Spacer(modifier = Modifier.height(3.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                val outIcon = when (outputProfile) {
                    OutputDeviceProfile.BLUETOOTH -> AppIcons.BluetoothAudio
                    OutputDeviceProfile.WIRED_HEADPHONES -> AppIcons.Headphones
                    OutputDeviceProfile.SPEAKER -> AppIcons.Speaker
                }
                Icon(
                    imageVector = outIcon,
                    contentDescription = null,
                    tint = tokens.accentPrimary,
                    modifier = Modifier.size(14.dp)
                )
                Spacer(modifier = Modifier.width(5.dp))
                Text(
                    text = outputDeviceName,
                    style = MaterialTheme.typography.labelMedium,
                    color = tokens.textSecondary
                )
            }
        }

        Surface(
            modifier = Modifier
                .size(46.dp)
                .clip(CircleShape)
                .clickable(onClick = onToggleDsp),
            color = if (dspEnabled) tokens.accentPrimary.copy(alpha = 0.18f) else tokens.cardSurface,
            shape = CircleShape,
            border = BorderStroke(
                width = 1.5.dp,
                color = if (dspEnabled) tokens.accentPrimary else tokens.borderSubtle
            )
        ) {
            Box(contentAlignment = Alignment.Center) {
                Icon(
                    imageVector = AppIcons.PowerSettingsNew,
                    contentDescription = "Toggle DSP Engine",
                    tint = if (dspEnabled) tokens.accentPrimary else tokens.textMuted,
                    modifier = Modifier.size(24.dp)
                )
            }
        }
    }
}

@Composable
private fun DolbyConflictCard(
    label: String,
    details: String,
    onOpenDolbySettings: () -> Unit,
    onDismiss: () -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    Surface(
        modifier = Modifier.fillMaxWidth(),
        color = Color(0xFF141005),
        shape = RoundedCornerShape(16.dp),
        border = BorderStroke(1.dp, AccentAmber.copy(alpha = 0.65f))
    ) {
        Column(modifier = Modifier.padding(12.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = AppIcons.WarningAmber,
                        contentDescription = null,
                        tint = AccentAmber,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "$label Conflict Check",
                        style = MaterialTheme.typography.titleMedium,
                        color = AccentAmber,
                        fontWeight = FontWeight.Bold
                    )
                }
                IconButton(
                    onClick = onDismiss,
                    modifier = Modifier.size(24.dp)
                ) {
                    Icon(
                        imageVector = AppIcons.Close,
                        contentDescription = "Dismiss Dolby warning",
                        tint = Color(0xFFD5C4A1),
                        modifier = Modifier.size(16.dp)
                    )
                }
            }

            Spacer(modifier = Modifier.height(4.dp))
            Text(
                text = details,
                style = MaterialTheme.typography.bodyMedium,
                color = Color(0xFFE5D7BC)
            )
            Spacer(modifier = Modifier.height(10.dp))
            Button(
                onClick = onOpenDolbySettings,
                colors = ButtonDefaults.buttonColors(
                    containerColor = AccentAmber,
                    contentColor = Color.Black
                ),
                shape = RoundedCornerShape(10.dp)
            ) {
                Icon(
                    imageVector = AppIcons.OpenInNew,
                    contentDescription = null,
                    modifier = Modifier.size(16.dp)
                )
                Spacer(modifier = Modifier.width(6.dp))
                Text(
                    text = "Open Dolby / Sound Settings",
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PresetAndOutputCard(
    allPresets: List<EqPreset>,
    activePreset: EqPreset?,
    isModified: Boolean,
    autoDeviceSwitch: Boolean,
    outputDeviceName: String,
    onSelectPreset: (String) -> Unit,
    onOpenManager: () -> Unit,
    onQuickSave: () -> Unit,
    onToggleAutoDevice: (Boolean) -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    Surface(
        modifier = Modifier.fillMaxWidth(),
        color = tokens.cardSurface,
        shape = RoundedCornerShape(18.dp),
        border = BorderStroke(1.dp, tokens.borderSubtle)
    ) {
        Column(modifier = Modifier.padding(12.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .clickable(onClick = onOpenManager)
                ) {
                    Text(
                        text = "PRO AUDIOPHILE PRESETS (${allPresets.size})",
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.textMuted
                    )
                    val title = (activePreset?.name ?: "Custom Profile") + if (isModified) " • Edited" else ""
                    Text(
                        text = title,
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.accentPrimary,
                        fontWeight = FontWeight.Bold
                    )
                    activePreset?.subtitle?.takeIf { it.isNotBlank() }?.let { sub ->
                        Text(
                            text = sub,
                            style = MaterialTheme.typography.labelSmall,
                            color = tokens.textSecondary,
                            maxLines = 1
                        )
                    }
                }

                Spacer(modifier = Modifier.width(6.dp))

                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Surface(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .clickable(onClick = onQuickSave),
                        color = tokens.elevatedSurface,
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, tokens.borderSubtle)
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(AppIcons.Add, contentDescription = null, tint = tokens.accentSecondary, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(3.dp))
                            Text("Save", style = MaterialTheme.typography.labelMedium, color = tokens.accentSecondary)
                        }
                    }

                    Surface(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .clickable(onClick = onOpenManager),
                        color = tokens.accentPrimary.copy(alpha = 0.14f),
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, tokens.accentPrimary.copy(alpha = 0.6f))
                    ) {
                        Box(modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp)) {
                            Text("All / AutoEQ", style = MaterialTheme.typography.labelMedium, color = tokens.accentPrimary)
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            // Quick Horizontal Preset Selector Strip
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                allPresets.forEach { preset ->
                    val selected = preset.id == activePreset?.id
                    FilterChip(
                        selected = selected,
                        onClick = { onSelectPreset(preset.id) },
                        label = {
                            Text(
                                text = preset.name.substringBefore(" ("),
                                style = MaterialTheme.typography.labelSmall
                            )
                        },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = tokens.accentSecondary.copy(alpha = 0.16f),
                            selectedLabelColor = tokens.accentSecondary,
                            containerColor = tokens.elevatedSurface,
                            labelColor = tokens.textSecondary
                        ),
                        border = FilterChipDefaults.filterChipBorder(
                            enabled = true,
                            selected = selected,
                            borderColor = tokens.borderSubtle,
                            selectedBorderColor = tokens.accentSecondary.copy(alpha = 0.7f)
                        )
                    )
                }
            }

            Spacer(modifier = Modifier.height(6.dp))

            // Per-Output-Device Auto Preset Memory Toggle
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Auto-Switch Preset by Output ($outputDeviceName)",
                    style = MaterialTheme.typography.labelSmall,
                    color = tokens.textSecondary,
                    modifier = Modifier.weight(1f)
                )
                Switch(
                    checked = autoDeviceSwitch,
                    onCheckedChange = onToggleAutoDevice,
                    colors = SwitchDefaults.colors(
                        checkedThumbColor = if (tokens.isLight) Color.White else Color.Black,
                        checkedTrackColor = tokens.accentSecondary,
                        uncheckedThumbColor = tokens.textSecondary,
                        uncheckedTrackColor = tokens.elevatedSurface,
                        uncheckedBorderColor = tokens.borderSubtle
                    )
                )
            }
        }
    }
}
