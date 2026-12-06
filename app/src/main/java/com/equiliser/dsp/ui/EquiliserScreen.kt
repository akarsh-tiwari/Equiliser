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
import androidx.compose.ui.platform.LocalView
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
import com.equiliser.dsp.ui.components.AutoEqCatalogSheet
import com.equiliser.dsp.ui.components.BackgroundThemeCard
import com.equiliser.dsp.ui.components.DynamicsAndSpatialSection
import com.equiliser.dsp.ui.components.EdgeGlowCustomizerSheet
import com.equiliser.dsp.ui.components.EdgeLightingCard
import com.equiliser.dsp.ui.components.EqualizerBandsSection
import com.equiliser.dsp.ui.components.FrequencyResponseGraph
import com.equiliser.dsp.ui.components.LiveVisualizerCard
import com.equiliser.dsp.ui.components.OverlayPermissionRationaleDialog
import com.equiliser.dsp.ui.components.PasteAutoEqDialog
import com.equiliser.dsp.ui.components.PresetManagerSheet
import com.equiliser.dsp.ui.components.PrivacyAndSecuritySheet
import com.equiliser.dsp.ui.components.QuickGuideDialog
import com.equiliser.dsp.ui.components.RecordAudioRationaleDialog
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
    val view = LocalView.current
    val snackbarHostState = remember { SnackbarHostState() }
    val tokens = LocalEquiliserTokens.current

    var showPresetSheet by remember { mutableStateOf(false) }
    var showAutoEqSheet by remember { mutableStateOf(false) }
    var showSaveDialog by remember { mutableStateOf(false) }
    var renameTarget by remember { mutableStateOf<EqPreset?>(null) }
    var showPasteAutoEqDialog by remember { mutableStateOf(false) }
    var showEdgeCustomizerSheet by remember { mutableStateOf(false) }
    var showPrivacySheet by remember { mutableStateOf(false) }
    var showQuickGuide by remember { mutableStateOf(false) }
    var autoOpenedOnboarding by remember { mutableStateOf(false) }
    var showRecordAudioRationale by remember { mutableStateOf(false) }
    var showOverlayRationale by remember { mutableStateOf(false) }

    LaunchedEffect(state.config.hasCompletedOnboarding) {
        if (!state.config.hasCompletedOnboarding && !autoOpenedOnboarding) {
            showQuickGuide = true
            autoOpenedOnboarding = true
        } else if (state.config.hasCompletedOnboarding && autoOpenedOnboarding) {
            showQuickGuide = false
        }
    }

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
                var isMediaMuted by remember { mutableStateOf(viewModel.isMediaStreamMuted()) }
                HeaderBar(
                    dspEnabled = state.config.dspEnabled,
                    permanentBackgroundMode = state.config.permanentBackgroundMode,
                    isCallActive = state.isCallActive && state.config.callClarityEnabled,
                    uiSoundsEnabled = !isMediaMuted,
                    outputProfile = state.connectedOutput.profile,
                    outputDeviceName = state.connectedOutput.deviceName,
                    onToggleUiSounds = {
                        isMediaMuted = viewModel.toggleMediaMute()
                        if (!isMediaMuted) viewModel.playUiTap(view)
                    },
                    onOpenPrivacySheet = {
                        viewModel.playUiTap(view)
                        showPrivacySheet = true
                    },
                    onOpenQuickGuide = {
                        viewModel.playUiTap(view)
                        showQuickGuide = true
                    },
                    onToggleDsp = {
                        viewModel.playUiTap(view)
                        viewModel.setDspEnabled(!state.config.dspEnabled)
                    }
                )

                if (state.dolbyStatus.isDetected && !state.config.dolbyAlertDismissed) {
                    DolbyConflictCard(
                        label = state.dolbyStatus.label,
                        details = state.dolbyStatus.details,
                        onOpenDolbySettings = { DolbyConflictDetector.launchDolbyOrSoundSettings(context) },
                        onDismiss = { viewModel.dismissDolbyAlert() }
                    )
                }

                PresetAndOutputCard(
                    allPresets = state.allPresets,
                    activePreset = state.activePreset,
                    activeAutoEqLabel = state.activeAutoEqProfile?.let { "${it.brand} ${it.model}" },
                    isModified = state.config.isModifiedFromPreset,
                    autoGenrePresetMode = state.config.autoGenrePresetMode,
                    adaptiveModeLabel = state.adaptiveModeLabel,
                    autoDeviceSwitch = state.config.autoDeviceSwitch,
                    autoPreviewOnTap = state.config.autoPreviewOnPresetTap,
                    isPreviewPlaying = state.isPreviewPlaying,
                    outputDeviceName = state.connectedOutput.deviceName,
                    onSelectPreset = {
                        viewModel.playUiTap(view)
                        viewModel.selectPreset(it)
                    },
                    onToggleAutoGenreMode = { enabled ->
                        viewModel.playUiTap(view)
                        if (enabled && !state.permissions.hasRecordAudio) {
                            showRecordAudioRationale = true
                        }
                        viewModel.setAutoGenrePresetMode(enabled)
                    },
                    onTriggerOrStopPreview = {
                        viewModel.playUiTap(view)
                        if (state.isPreviewPlaying) {
                            viewModel.stopPresetPreview()
                        } else {
                            viewModel.triggerPresetPreview()
                        }
                    },
                    onToggleAutoPreview = {
                        viewModel.playUiTap(view)
                        viewModel.setAutoPreviewOnPresetTap(it)
                    },
                    onOpenManager = {
                        viewModel.playUiTap(view)
                        showPresetSheet = true
                    },
                    onOpenAutoEq = {
                        viewModel.playUiTap(view)
                        showAutoEqSheet = true
                    },
                    onQuickSave = {
                        viewModel.playUiTap(view)
                        showSaveDialog = true
                    },
                    onToggleAutoDevice = {
                        viewModel.playUiTap(view)
                        viewModel.setAutoDeviceSwitch(it)
                    }
                )

                BackgroundThemeCard(
                    activeTheme = state.config.backgroundTheme,
                    customBgPrimaryArgb = state.config.customBackgroundPrimaryArgb,
                    customBgSecondaryArgb = state.config.customBackgroundSecondaryArgb,
                    customBgSolidOnly = state.config.customBackgroundSolidOnly,
                    customAccentArgb = state.config.customThemeAccentArgb,
                    onSelectTheme = {
                        viewModel.playUiTap(view)
                        viewModel.setBackgroundTheme(it)
                    },
                    onCustomBgPrimaryChange = { viewModel.setCustomBackgroundPrimary(it) },
                    onCustomBgSecondaryChange = { viewModel.setCustomBackgroundSecondary(it) },
                    onCustomBgSolidOnlyChange = { viewModel.setCustomBackgroundSolidOnly(it) },
                    onCustomAccentChange = { viewModel.setCustomThemeAccent(it) }
                )

                LiveVisualizerCard(
                    frameFlow = viewModel.visualizerFrame,
                    enabled = state.config.dspEnabled && state.config.visualizerEnabled,
                    style = state.config.visualizerStyle,
                    palette = state.config.visualizerPalette,
                    sensitivity = state.config.visualizerSensitivity,
                    smoothing = state.config.visualizerSmoothing,
                    hasRecordAudioPermission = state.permissions.hasRecordAudio,
                    onToggleEnabled = { enabled ->
                        if (enabled && !state.permissions.hasRecordAudio) {
                            showRecordAudioRationale = true
                        }
                        viewModel.setVisualizerEnabled(enabled)
                    },
                    onSelectStyle = { viewModel.setVisualizerStyle(it) },
                    onSelectPalette = { viewModel.setVisualizerPalette(it) },
                    onSensitivityChange = { viewModel.setVisualizerSensitivity(it) },
                    onSmoothingChange = { viewModel.setVisualizerSmoothing(it) },
                    onRequestAudioPermission = { showRecordAudioRationale = true },
                    onUiTap = { viewModel.playUiTap(it) }
                )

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
                            showRecordAudioRationale = true
                        }
                        viewModel.setEdgeLightingEnabled(context, enabled)
                    },
                    onToggleOverlayOverOtherApps = { enabled ->
                        if (enabled && !state.permissions.canDrawOverlays) {
                            showOverlayRationale = true
                        } else {
                            if (enabled && !state.permissions.hasRecordAudio) {
                                showRecordAudioRationale = true
                            }
                            viewModel.setEdgeOverlayOverOtherApps(context, enabled)
                        }
                    },
                    onRequestOverlayPermission = { showOverlayRationale = true },
                    onTriggerModeChange = { viewModel.setEdgeTriggerMode(it) },
                    onThicknessChange = { viewModel.setEdgeThicknessDp(it) },
                    onGlowBlurChange = { viewModel.setEdgeGlowBlurDp(it) },
                    onOpacityChange = { viewModel.setEdgeOpacity(it) },
                    onSpeedChange = { viewModel.setEdgeSpeed(it) },
                    onColorThemeChange = { viewModel.setEdgeColorTheme(it) },
                    onCustomColorChange = { viewModel.setEdgeCustomColorArgb(it) },
                    onOpenFullCustomizer = { showEdgeCustomizerSheet = true },
                    onUiTap = { viewModel.playUiTap(it) }
                )

                FrequencyResponseGraph(
                    bands = state.config.bands,
                    bassBoostPercent = state.config.bassBoostPercent,
                    effectivePreampDb = state.effectivePreampDb,
                    netOutputPeakDb = state.netOutputPeakDb,
                    limiterEnabled = state.config.limiterEnabled,
                    dspEnabled = state.config.dspEnabled,
                    stageMode = state.config.stageMode,
                    selectedBandIndex = state.selectedBandIndex,
                    onSelectBand = { viewModel.selectBand(it) },
                    autoEqProfileId = state.config.autoEqProfileId,
                    subBassPunchPercent = state.config.subBassPunchPercent,
                    fidelityEnhancerPercent = state.config.fidelityEnhancerPercent,
                    nightModeEnabled = state.config.nightModeEnabled
                )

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

                DynamicsAndSpatialSection(
                    preampDb = state.config.preampDb,
                    effectivePreampDb = state.effectivePreampDb,
                    autoPreamp = state.config.autoPreamp,
                    limiterEnabled = state.config.limiterEnabled,
                    mbcEnabled = state.config.mbcEnabled,
                    bassBoostPercent = state.config.bassBoostPercent,
                    virtualizerPercent = state.config.virtualizerPercent,
                    activeAutoEqProfile = state.activeAutoEqProfile,
                    binaural3dEnabled = state.config.binaural3dEnabled,
                    binauralRoomSizePercent = state.config.binauralRoomSizePercent,
                    binauralSurroundIntensityPercent = state.config.binauralSurroundIntensityPercent,
                    subBassPunchPercent = state.config.subBassPunchPercent,
                    fidelityEnhancerPercent = state.config.fidelityEnhancerPercent,
                    nightModeEnabled = state.config.nightModeEnabled,
                    orbit3dEnabled = state.config.orbit3dEnabled,
                    orbit3dSpeedHz = state.config.orbit3dSpeedHz,
                    orbit3dDepthPercent = state.config.orbit3dDepthPercent,
                    stereoBalance = state.config.stereoBalance,
                    attachGlobalMix = state.config.attachGlobalMix,
                    permanentBackgroundMode = state.config.permanentBackgroundMode,
                    ultraLowBatteryMode = state.config.ultraLowBatteryMode,
                    callClarityEnabled = state.config.callClarityEnabled,
                    isCallActive = state.isCallActive,
                    isBatteryUnrestricted = state.permissions.isBatteryUnrestricted,
                    activeSessions = state.activeSessions,
                    engineStatus = state.engineStatus,
                    onOpenAutoEqPicker = { showAutoEqSheet = true },
                    onClearAutoEq = { viewModel.setAutoEqProfile(null) },
                    onBinaural3dEnabledChange = { viewModel.setBinaural3dEnabled(it) },
                    onBinauralRoomSizeChange = { viewModel.setBinauralRoomSizePercent(it) },
                    onBinauralSurroundIntensityChange = { viewModel.setBinauralSurroundIntensityPercent(it) },
                    onSubBassPunchChange = { viewModel.setSubBassPunchPercent(it) },
                    onFidelityEnhancerChange = { viewModel.setFidelityEnhancerPercent(it) },
                    onNightModeChange = { viewModel.setNightModeEnabled(it) },
                    onPreampChange = { viewModel.setPreampDb(it) },
                    onAutoPreampChange = { viewModel.setAutoPreamp(it) },
                    onLimiterChange = { viewModel.setLimiterEnabled(it) },
                    onMbcChange = { viewModel.setMbcEnabled(it) },
                    onBassBoostChange = { viewModel.setBassBoostPercent(it) },
                    onVirtualizerChange = { viewModel.setVirtualizerPercent(it) },
                    onOrbit3dEnabledChange = { viewModel.setOrbit3dEnabled(it) },
                    onOrbit3dSpeedChange = { viewModel.setOrbit3dSpeedHz(it) },
                    onOrbit3dDepthChange = { viewModel.setOrbit3dDepthPercent(it) },
                    onStereoBalanceChange = { viewModel.setStereoBalance(it) },
                    onAttachGlobalMixChange = { viewModel.setAttachGlobalMix(it) },
                    onPermanentBackgroundChange = { viewModel.setPermanentBackgroundMode(context, it) },
                    onUltraLowBatteryChange = { viewModel.setUltraLowBatteryMode(it) },
                    onCallClarityChange = { viewModel.setCallClarityEnabled(it) },
                    onRequestBatteryWhitelist = { viewModel.requestBatteryOptimizationWhitelist(context) },
                    onUiTap = { viewModel.playUiTap(it) }
                )

                Spacer(modifier = Modifier.height(12.dp))
            }
        }

        if (state.config.dspEnabled && state.config.edgeLightingEnabled) {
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
            onOpenAutoEqCatalog = {
                showPresetSheet = false
                showAutoEqSheet = true
            },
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

    if (showAutoEqSheet) {
        AutoEqCatalogSheet(
            activeProfileId = state.config.autoEqProfileId,
            onDismiss = { showAutoEqSheet = false },
            onSelectProfile = { viewModel.setAutoEqProfile(it) }
        )
    }

    if (showSaveDialog) {
        val baseName = state.activePreset?.name?.let { "$it Custom" } ?: "Custom Studio Curve"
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

    if (showEdgeCustomizerSheet) {
        EdgeGlowCustomizerSheet(
            config = state.config,
            canDrawOverlays = state.permissions.canDrawOverlays,
            onDismiss = { showEdgeCustomizerSheet = false },
            onToggleOverlayOverOtherApps = { enabled ->
                if (enabled && !state.permissions.canDrawOverlays) {
                    showEdgeCustomizerSheet = false
                    showOverlayRationale = true
                } else {
                    viewModel.setEdgeOverlayOverOtherApps(context, enabled)
                }
            },
            onTriggerModeChange = { viewModel.setEdgeTriggerMode(it) },
            onColorThemeChange = { viewModel.setEdgeColorTheme(it) },
            onCustomStop1Change = { viewModel.setEdgeCustomColorArgb(it) },
            onCustomStop2Change = { viewModel.setEdgeCustomStop2Argb(it) },
            onCustomStop3Change = { viewModel.setEdgeCustomStop3Argb(it) },
            onUseThreeStopsChange = { viewModel.setEdgeUseThreeStops(it) },
            onBassColorChange = { viewModel.setEdgeBassColorArgb(it) },
            onVocalColorChange = { viewModel.setEdgeVocalColorArgb(it) },
            onThicknessChange = { viewModel.setEdgeThicknessDp(it) },
            onCornerRadiusChange = { viewModel.setEdgeCornerRadiusDp(it) },
            onGlowBlurChange = { viewModel.setEdgeGlowBlurDp(it) },
            onOpacityChange = { viewModel.setEdgeOpacity(it) },
            onPulseSensitivityChange = { viewModel.setEdgePulseSensitivity(it) },
            onSpeedChange = { viewModel.setEdgeSpeed(it) },
            onUiTap = { viewModel.playUiTap(it) }
        )
    }

    if (showPrivacySheet) {
        PrivacyAndSecuritySheet(
            integrityReport = state.integrityReport,
            callClarityEnabled = state.config.callClarityEnabled,
            isCallActive = state.isCallActive,
            onToggleCallClarity = {
                viewModel.playUiTap(view)
                viewModel.setCallClarityEnabled(it)
            },
            onDismiss = { showPrivacySheet = false }
        )
    }

    if (showQuickGuide) {
        QuickGuideDialog(
            onGotIt = {
                viewModel.playUiTap(view)
                showQuickGuide = false
                if (!state.config.hasCompletedOnboarding) {
                    viewModel.completeOnboarding()
                }
            }
        )
    }

    if (showRecordAudioRationale) {
        RecordAudioRationaleDialog(
            onDismiss = { showRecordAudioRationale = false },
            onConfirmAllow = {
                showRecordAudioRationale = false
                onRequestRecordAudioPermission()
            }
        )
    }

    if (showOverlayRationale) {
        OverlayPermissionRationaleDialog(
            onDismiss = { showOverlayRationale = false },
            onOpenSettings = {
                showOverlayRationale = false
                viewModel.setEdgeOverlayOverOtherApps(context, true)
            }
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
    isCallActive: Boolean,
    uiSoundsEnabled: Boolean,
    outputProfile: OutputDeviceProfile,
    outputDeviceName: String,
    onToggleUiSounds: () -> Unit,
    onOpenPrivacySheet: () -> Unit,
    onOpenQuickGuide: () -> Unit,
    onToggleDsp: () -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "EQUILISER PRO",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary
                )
                Spacer(modifier = Modifier.width(8.dp))
                Box(
                    modifier = Modifier
                        .background(
                            color = when {
                                isCallActive -> Color(0xFF00E676).copy(alpha = 0.18f)
                                dspEnabled -> tokens.accentSecondary.copy(alpha = 0.16f)
                                else -> tokens.elevatedSurface
                            },
                            shape = RoundedCornerShape(50)
                        )
                        .padding(horizontal = 8.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = when {
                            isCallActive -> "CALL CLARITY ON"
                            !dspEnabled -> "BYPASSED"
                            permanentBackgroundMode -> "SILENT 0-NOTIF BG"
                            else -> "ZERO-NOTIF DSP ON"
                        },
                        style = MaterialTheme.typography.labelSmall,
                        color = when {
                            isCallActive -> Color(0xFF00E676)
                            dspEnabled -> tokens.accentSecondary
                            else -> tokens.textMuted
                        },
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
                    color = tokens.textSecondary,
                    maxLines = 1,
                    modifier = Modifier.weight(1f, fill = false)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Surface(
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .clickable(onClick = onOpenQuickGuide),
                    color = tokens.accentPrimary.copy(alpha = 0.12f),
                    shape = RoundedCornerShape(50),
                    border = BorderStroke(1.dp, tokens.accentPrimary.copy(alpha = 0.45f))
                ) {
                    Text(
                        text = "? Quick Guide",
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.accentPrimary,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp)
                    )
                }
            }
        }

        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Surface(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .clickable(onClick = onToggleUiSounds),
                color = if (uiSoundsEnabled) tokens.elevatedSurface else tokens.cardSurface,
                shape = CircleShape,
                border = BorderStroke(
                    width = 1.dp,
                    color = if (uiSoundsEnabled) tokens.accentSecondary.copy(alpha = 0.55f) else tokens.borderSubtle
                )
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Icon(
                        imageVector = if (uiSoundsEnabled) AppIcons.VolumeUp else AppIcons.VolumeOff,
                        contentDescription = if (uiSoundsEnabled) "Mute tactile pop sounds" else "Enable tactile pop sounds",
                        tint = if (uiSoundsEnabled) tokens.accentSecondary else tokens.textMuted,
                        modifier = Modifier.size(19.dp)
                    )
                }
            }

            Surface(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .clickable(onClick = onOpenPrivacySheet),
                color = tokens.elevatedSurface,
                shape = CircleShape,
                border = BorderStroke(1.dp, tokens.borderSubtle)
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Icon(
                        imageVector = AppIcons.Shield,
                        contentDescription = "Privacy & Security Status",
                        tint = tokens.accentPrimary,
                        modifier = Modifier.size(19.dp)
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
}

@Composable
private fun DolbyConflictCard(
    label: String,
    details: String,
    onOpenDolbySettings: () -> Unit,
    onDismiss: () -> Unit
) {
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
                        contentDescription = "Dismiss warning",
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
                    text = "Open System Sound Settings",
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
    activeAutoEqLabel: String?,
    isModified: Boolean,
    autoGenrePresetMode: Boolean,
    adaptiveModeLabel: String,
    autoDeviceSwitch: Boolean,
    autoPreviewOnTap: Boolean,
    isPreviewPlaying: Boolean,
    outputDeviceName: String,
    onSelectPreset: (String) -> Unit,
    onToggleAutoGenreMode: (Boolean) -> Unit,
    onTriggerOrStopPreview: () -> Unit,
    onToggleAutoPreview: (Boolean) -> Unit,
    onOpenManager: () -> Unit,
    onOpenAutoEq: () -> Unit,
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
                        text = if (autoGenrePresetMode) {
                            "SMART AUTO PRESET • 8-GENRE LIVE MATCH"
                        } else {
                            "PRO AUDIOPHILE PRESETS (${allPresets.size})"
                        },
                        style = MaterialTheme.typography.labelSmall,
                        color = if (autoGenrePresetMode) tokens.accentSecondary else tokens.textMuted
                    )
                    val baseTitle = activePreset?.name ?: "Custom Profile"
                    val title = when {
                        autoGenrePresetMode -> baseTitle
                        isModified -> "$baseTitle • Edited"
                        else -> baseTitle
                    }
                    Text(
                        text = title,
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.accentPrimary,
                        fontWeight = FontWeight.Bold
                    )
                    val subtitleText = when {
                        activeAutoEqLabel != null -> "AutoEQ: $activeAutoEqLabel"
                        autoGenrePresetMode -> activePreset?.subtitle ?: "Listening to spectral balance • 2-tick dwell + sticky lock"
                        else -> activePreset?.subtitle
                    }
                    subtitleText?.takeIf { it.isNotBlank() }?.let { sub ->
                        Text(
                            text = sub,
                            style = MaterialTheme.typography.labelSmall,
                            color = if (activeAutoEqLabel != null) AccentAmber else tokens.textSecondary,
                            maxLines = 1
                        )
                    }
                }

                Spacer(modifier = Modifier.width(6.dp))

                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Surface(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .clickable(onClick = onOpenAutoEq),
                        color = if (activeAutoEqLabel != null) AccentAmber.copy(alpha = 0.16f) else tokens.elevatedSurface,
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(
                            1.dp,
                            if (activeAutoEqLabel != null) AccentAmber.copy(alpha = 0.7f) else tokens.borderSubtle
                        )
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 9.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(
                                AppIcons.Headphones,
                                contentDescription = null,
                                tint = if (activeAutoEqLabel != null) AccentAmber else tokens.accentSecondary,
                                modifier = Modifier.size(14.dp)
                            )
                            Spacer(Modifier.width(3.dp))
                            Text(
                                "AutoEQ",
                                style = MaterialTheme.typography.labelMedium,
                                color = if (activeAutoEqLabel != null) AccentAmber else tokens.accentSecondary
                            )
                        }
                    }

                    Surface(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .clickable(onClick = onQuickSave),
                        color = tokens.elevatedSurface,
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, tokens.borderSubtle)
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 9.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(AppIcons.Add, contentDescription = null, tint = tokens.accentSecondary, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(2.dp))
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
                        Box(modifier = Modifier.padding(horizontal = 9.dp, vertical = 7.dp)) {
                            Text("Presets", style = MaterialTheme.typography.labelMedium, color = tokens.accentPrimary)
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                FilterChip(
                    selected = autoGenrePresetMode,
                    onClick = { onToggleAutoGenreMode(!autoGenrePresetMode) },
                    label = {
                        Text(
                            text = "Smart Auto-Adaptive",
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold
                        )
                    },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = tokens.accentPrimary.copy(alpha = 0.22f),
                        selectedLabelColor = tokens.accentPrimary,
                        containerColor = tokens.elevatedSurface,
                        labelColor = tokens.textPrimary
                    ),
                    border = FilterChipDefaults.filterChipBorder(
                        enabled = true,
                        selected = autoGenrePresetMode,
                        borderColor = tokens.accentPrimary.copy(alpha = 0.4f),
                        selectedBorderColor = tokens.accentPrimary
                    )
                )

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

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Surface(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .clickable(onClick = onTriggerOrStopPreview),
                    color = if (isPreviewPlaying) tokens.accentSecondary.copy(alpha = 0.18f) else tokens.elevatedSurface,
                    shape = RoundedCornerShape(10.dp),
                    border = BorderStroke(
                        width = 1.dp,
                        color = if (isPreviewPlaying) tokens.accentSecondary else tokens.borderSubtle
                    )
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 11.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            imageVector = if (isPreviewPlaying) AppIcons.Stop else AppIcons.PlayArrow,
                            contentDescription = null,
                            tint = if (isPreviewPlaying) tokens.accentSecondary else tokens.accentPrimary,
                            modifier = Modifier.size(16.dp)
                        )
                        Spacer(modifier = Modifier.width(5.dp))
                        Text(
                            text = if (isPreviewPlaying) "Stop Preview" else "Preview Sound (2.5s)",
                            style = MaterialTheme.typography.labelSmall,
                            color = if (isPreviewPlaying) tokens.accentSecondary else tokens.accentPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }

                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = "Auto-Preview",
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.textSecondary
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Switch(
                        checked = autoPreviewOnTap,
                        onCheckedChange = onToggleAutoPreview,
                        colors = SwitchDefaults.colors(
                            checkedThumbColor = if (tokens.isLight) Color.White else Color.Black,
                            checkedTrackColor = tokens.accentPrimary,
                            uncheckedThumbColor = tokens.textSecondary,
                            uncheckedTrackColor = tokens.elevatedSurface,
                            uncheckedBorderColor = tokens.borderSubtle
                        )
                    )
                }
            }

            Spacer(modifier = Modifier.height(4.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Auto-Select Preset by Song / Audio",
                        style = MaterialTheme.typography.labelSmall,
                        color = if (autoGenrePresetMode) tokens.accentPrimary else tokens.textPrimary,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = "Analyzes de-biased pre-EQ spectrum to balance bass, vocals & highs",
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.textSecondary
                    )
                }
                Switch(
                    checked = autoGenrePresetMode,
                    onCheckedChange = onToggleAutoGenreMode,
                    colors = SwitchDefaults.colors(
                        checkedThumbColor = if (tokens.isLight) Color.White else Color.Black,
                        checkedTrackColor = tokens.accentPrimary,
                        uncheckedThumbColor = tokens.textSecondary,
                        uncheckedTrackColor = tokens.elevatedSurface,
                        uncheckedBorderColor = tokens.borderSubtle
                    )
                )
            }

            Spacer(modifier = Modifier.height(4.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Auto-Switch Profile by Output ($outputDeviceName)",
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
