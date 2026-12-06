package com.equiliser.dsp.viewmodel

import android.Manifest
import android.annotation.SuppressLint
import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import android.view.View
import androidx.core.content.ContextCompat
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.equiliser.dsp.EquiliserApp
import com.equiliser.dsp.audio.BiquadMath
import com.equiliser.dsp.audio.DolbyConflictDetector
import com.equiliser.dsp.model.ActiveSessionInfo
import com.equiliser.dsp.model.AppBackgroundTheme
import com.equiliser.dsp.model.AutoEqHeadphoneProfile
import com.equiliser.dsp.model.ConnectedAudioOutput
import com.equiliser.dsp.model.DolbyConflictStatus
import com.equiliser.dsp.model.EdgeColorTheme
import com.equiliser.dsp.model.EdgeTriggerMode
import com.equiliser.dsp.model.EqPreset
import com.equiliser.dsp.model.EqStageMode
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.model.VisualizerFrame
import com.equiliser.dsp.model.VisualizerPalette
import com.equiliser.dsp.model.VisualizerStyle
import com.equiliser.dsp.preset.AutoEqDatabase
import com.equiliser.dsp.preset.AutoEqParser
import com.equiliser.dsp.preset.BuiltInPresets
import com.equiliser.dsp.security.IntegrityReport
import com.equiliser.dsp.service.EquiliserDspService
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

data class EnvironmentPermissions(
    val hasRecordAudio: Boolean = false,
    val canDrawOverlays: Boolean = false,
    val isBatteryUnrestricted: Boolean = false
)

data class EquiliserUiState(
    val config: PersistedDspConfig = PersistedDspConfig(),
    val allPresets: List<EqPreset> = BuiltInPresets.ALL,
    val activePreset: EqPreset? = BuiltInPresets.ALL.first(),
    val activeAutoEqProfile: AutoEqHeadphoneProfile? = null,
    val connectedOutput: ConnectedAudioOutput = ConnectedAudioOutput(),
    val activeSessions: List<ActiveSessionInfo> = emptyList(),
    val engineStatus: String = "DSP Ready",
    val dolbyStatus: DolbyConflictStatus = DolbyConflictStatus(),
    val permissions: EnvironmentPermissions = EnvironmentPermissions(),
    val selectedBandIndex: Int = 0,
    val effectivePreampDb: Float = 0f,
    val maxPeakBoostDb: Float = 0f,
    val netOutputPeakDb: Float = 0f,
    val isClippingRisk: Boolean = false,
    val isCallActive: Boolean = false,
    val isPreviewPlaying: Boolean = false,
    val adaptiveModeLabel: String = "Studio Reference Baseline",
    val integrityReport: IntegrityReport = IntegrityReport(
        validSignature = true,
        packageIntact = true,
        hookDetected = false,
        debuggerAttached = false,
        installerSource = null
    )
)

class EquiliserViewModel(application: Application) : AndroidViewModel(application) {

    private val app = application as EquiliserApp
    private val repo = app.repository

    private val _selectedBandIndex = MutableStateFlow(0)
    private val _dolbyStatus = MutableStateFlow(DolbyConflictDetector.inspect(application))
    private val _permissions = MutableStateFlow(inspectPermissions(application))

    private val _bannerMessage = MutableStateFlow<String?>(null)
    val bannerMessage: StateFlow<String?> = _bannerMessage.asStateFlow()

    val visualizerFrame: StateFlow<VisualizerFrame> = app.visualizerEngine.frameFlow

    val uiState: StateFlow<EquiliserUiState> = combine(
        combine(
            repo.configFlow,
            app.dspEngine.adaptiveBandOffsetsFlow,
            app.dspEngine.adaptiveModeLabelFlow
        ) { cfg, adaptiveOffsets, adaptiveLabel ->
            Triple(cfg, adaptiveOffsets, adaptiveLabel)
        },
        app.deviceMonitor.currentOutput,
        app.dspEngine.activeSessions,
        combine(
            app.dspEngine.engineStatusMessage,
            app.dspEngine.isCallActiveFlow,
            app.uiSoundController.isPreviewPlaying
        ) { statusMsg, callActive, previewPlaying ->
            Triple(statusMsg, callActive, previewPlaying)
        },
        combine(_selectedBandIndex, _dolbyStatus, _permissions) { idx, dolby, perms ->
            Triple(idx, dolby, perms)
        }
    ) { (cfg, _, _), output, sessions, (statusMsg, callActive, previewPlaying), (selectedIdx, dolby, perms) ->
        val allPresets = BuiltInPresets.ALL + cfg.customPresets
        val activePreset = repo.findPreset(cfg.activePresetId, cfg.customPresets)
        val resolvedAdaptiveLabel = if (cfg.autoGenrePresetMode) {
            activePreset?.name ?: "Listening for audio…"
        } else {
            "Manual Preset"
        }
        val activeAutoEq = AutoEqDatabase.profileForId(cfg.autoEqProfileId)
        val maxBoost = BiquadMath.maxPositivePeakDb(
            bands = cfg.bands,
            bassBoostPercent = cfg.bassBoostPercent,
            autoEqProfileId = cfg.autoEqProfileId,
            subBassPunchPercent = cfg.subBassPunchPercent,
            fidelityEnhancerPercent = cfg.fidelityEnhancerPercent,
            nightModeEnabled = cfg.nightModeEnabled
        )
        val effPreamp = BiquadMath.effectivePreampDb(
            manualPreampDb = cfg.preampDb,
            autoPreamp = cfg.autoPreamp,
            bands = cfg.bands,
            bassBoostPercent = cfg.bassBoostPercent,
            autoEqProfileId = cfg.autoEqProfileId,
            subBassPunchPercent = cfg.subBassPunchPercent,
            fidelityEnhancerPercent = cfg.fidelityEnhancerPercent,
            nightModeEnabled = cfg.nightModeEnabled
        )
        val netPeak = effPreamp + maxBoost
        EquiliserUiState(
            config = cfg,
            allPresets = allPresets,
            activePreset = activePreset,
            activeAutoEqProfile = activeAutoEq,
            connectedOutput = output,
            activeSessions = sessions,
            engineStatus = statusMsg,
            dolbyStatus = dolby,
            permissions = perms,
            selectedBandIndex = selectedIdx.coerceIn(0, 9),
            effectivePreampDb = effPreamp,
            maxPeakBoostDb = maxBoost,
            netOutputPeakDb = netPeak,
            isClippingRisk = netPeak > 0.15f,
            isCallActive = callActive,
            isPreviewPlaying = previewPlaying,
            adaptiveModeLabel = resolvedAdaptiveLabel,
            integrityReport = app.integrityReport
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5000),
        initialValue = EquiliserUiState()
    )

    private fun inspectPermissions(context: Context): EnvironmentPermissions {
        val hasAudio = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        val canOverlay = Settings.canDrawOverlays(context)
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val batteryOk = pm?.isIgnoringBatteryOptimizations(context.packageName) == true
        return EnvironmentPermissions(
            hasRecordAudio = hasAudio,
            canDrawOverlays = canOverlay,
            isBatteryUnrestricted = batteryOk
        )
    }

    fun refreshEnvironment(context: Context) {
        val cfg = repo.configFlow.value
        app.deviceMonitor.refresh()
        _dolbyStatus.value = DolbyConflictDetector.inspect(context)
        _permissions.value = inspectPermissions(context)
        if (cfg.dspEnabled) {
            app.ensureSessionActive()
            app.visualizerEngine.refreshCaptureSession()
            if (!cfg.permanentBackgroundMode) {
                EquiliserDspService.clearAllNotifications(context)
            }
            EquiliserDspService.ensureRunning(context, cfg.permanentBackgroundMode)
        } else {
            app.uiSoundController.stopPreview(app.dspEngine)
            app.dspEngine.bypassAndReleaseAllImmediate()
            app.visualizerEngine.onConfigChanged(cfg)
            EquiliserDspService.clearAllNotifications(context)
            context.stopService(Intent(context, EquiliserDspService::class.java))
        }
    }

    fun setUiForegroundVisible(visible: Boolean) {
        app.visualizerEngine.setUiVisible(visible)
    }

    fun clearBannerMessage() {
        _bannerMessage.value = null
    }

    fun showBanner(message: String) {
        _bannerMessage.value = message
    }

    fun selectBand(index: Int) {
        _selectedBandIndex.value = index.coerceIn(0, 9)
    }

    fun setDspEnabled(enabled: Boolean) {
        viewModelScope.launch {
            if (!enabled) {
                app.uiSoundController.stopPreview(app.dspEngine)
                app.dspEngine.bypassAndReleaseAllImmediate()
                repo.updateConfig { it.copy(dspEnabled = false) }
                val offCfg = repo.configFlow.value
                app.visualizerEngine.onConfigChanged(offCfg)
                EquiliserDspService.clearAllNotifications(app)
                app.stopService(Intent(app, EquiliserDspService::class.java))
                _bannerMessage.value = "Power OFF — All EQ, Sound Effects, Visualizer & Edge Glow Stopped"
            } else {
                repo.updateConfig { it.copy(dspEnabled = true) }
                app.ensureSessionActive()
                val cfg = repo.configFlow.value
                app.dspEngine.applyConfig(cfg)
                app.visualizerEngine.onConfigChanged(cfg)
                EquiliserDspService.ensureRunning(app, cfg.permanentBackgroundMode)
                val presetName = repo.findPreset(cfg.activePresetId, cfg.customPresets)?.name ?: cfg.activePresetId
                _bannerMessage.value = "Power ON — $presetName"
            }
        }
    }

    fun isMediaStreamMuted(): Boolean {
        val am = app.getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager ?: return false
        return am.isStreamMute(android.media.AudioManager.STREAM_MUSIC)
    }

    fun toggleMediaMute(): Boolean {
        val am = app.getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager ?: return false
        val currentlyMuted = am.isStreamMute(android.media.AudioManager.STREAM_MUSIC)
        am.adjustStreamVolume(
            android.media.AudioManager.STREAM_MUSIC,
            if (currentlyMuted) android.media.AudioManager.ADJUST_UNMUTE else android.media.AudioManager.ADJUST_MUTE,
            android.media.AudioManager.FLAG_SHOW_UI
        )
        return !currentlyMuted
    }

    fun setAttachGlobalMix(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(attachGlobalMix = enabled) }
        }
    }

    fun setPermanentBackgroundMode(context: Context, enabled: Boolean) {
        viewModelScope.launch {
            if (enabled) {
                app.ensureSessionActive()
            }
            repo.updateConfig { it.copy(permanentBackgroundMode = enabled) }
            if (enabled) {
                EquiliserDspService.ensureRunning(context, permanentBackground = true)
                val perms = inspectPermissions(context)
                _permissions.value = perms
                if (!perms.isBatteryUnrestricted) {
                    requestBatteryOptimizationWhitelist(context)
                }
                _bannerMessage.value = "Silent Background Mode ON (keeps EQ active after Recents swipe with zero notifications)"
            } else {
                EquiliserDspService.clearAllNotifications(context)
                EquiliserDspService.ensureRunning(context, permanentBackground = false)
                _bannerMessage.value = "Auto-Stop on Recents Swipe ON • Zero notifications"
            }
        }
    }

    fun setUltraLowBatteryMode(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(ultraLowBatteryMode = enabled) }
            _bannerMessage.value = if (enabled) {
                "Ultra-Low Battery Idle Suspend ON (0.0% DSP/visualizer overhead when silent)"
            } else {
                "Ultra-Low Battery Idle Suspend OFF"
            }
        }
    }

    fun setBackgroundTheme(theme: AppBackgroundTheme) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(backgroundTheme = theme) }
        }
    }

    fun setCustomBackgroundPrimary(argb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    backgroundTheme = AppBackgroundTheme.CUSTOM_GRADIENT,
                    customBackgroundPrimaryArgb = argb
                )
            }
        }
    }

    fun setCustomBackgroundSecondary(argb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    backgroundTheme = AppBackgroundTheme.CUSTOM_GRADIENT,
                    customBackgroundSecondaryArgb = argb,
                    customBackgroundSolidOnly = false
                )
            }
        }
    }

    fun setCustomBackgroundSolidOnly(solidOnly: Boolean) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    backgroundTheme = AppBackgroundTheme.CUSTOM_GRADIENT,
                    customBackgroundSolidOnly = solidOnly
                )
            }
        }
    }

    fun setCustomThemeAccent(argb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    backgroundTheme = AppBackgroundTheme.CUSTOM_GRADIENT,
                    customThemeAccentArgb = argb
                )
            }
        }
    }

    @SuppressLint("BatteryLife")
    fun requestBatteryOptimizationWhitelist(context: Context) {
        val pkgUri = Uri.parse("package:${context.packageName}")
        val directIntent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkgUri).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching {
            context.startActivity(directIntent)
        }.onFailure {
            val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { context.startActivity(fallback) }
        }
    }

    fun openOverlayPermissionSettings(context: Context) {
        val pkgUri = Uri.parse("package:${context.packageName}")
        val overlayIntent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, pkgUri).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching {
            context.startActivity(overlayIntent)
        }.onFailure {
            val appSettings = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkgUri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { context.startActivity(appSettings) }
        }
    }

    fun setVisualizerEnabled(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(visualizerEnabled = enabled) }
        }
    }

    fun setVisualizerStyle(style: VisualizerStyle) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(visualizerStyle = style) }
        }
    }

    fun setVisualizerPalette(palette: VisualizerPalette) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(visualizerPalette = palette) }
        }
    }

    fun setVisualizerSensitivity(sensitivity: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(visualizerSensitivity = sensitivity.coerceIn(0.4f, 2.5f)) }
        }
    }

    fun setVisualizerSmoothing(smoothing: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(visualizerSmoothing = smoothing.coerceIn(0.15f, 0.85f)) }
        }
    }

    fun setEdgeLightingEnabled(context: Context, enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            repo.updateConfig { it.copy(edgeLightingEnabled = enabled) }
            EquiliserDspService.ensureRunning(context, repo.configFlow.value.permanentBackgroundMode)
        }
    }

    fun setEdgeOverlayOverOtherApps(context: Context, enabled: Boolean) {
        if (enabled && !Settings.canDrawOverlays(context)) {
            viewModelScope.launch {
                repo.updateConfig {
                    it.copy(
                        edgeLightingEnabled = true,
                        edgeOverlayOverOtherApps = true
                    )
                }
            }
            _bannerMessage.value = "Allow 'Display over other apps' for outside-app Edge Glow"
            openOverlayPermissionSettings(context)
            return
        }
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeLightingEnabled = if (enabled) true else it.edgeLightingEnabled,
                    edgeOverlayOverOtherApps = enabled
                )
            }
            EquiliserDspService.ensureRunning(context, repo.configFlow.value.permanentBackgroundMode)
            _bannerMessage.value = if (enabled) {
                "Outside-App Overlay ON (auto-detaches immediately when music pauses)"
            } else {
                "In-App Edge Glow Only (Zero system notifications)"
            }
        }
    }

    fun setEdgeTriggerMode(mode: EdgeTriggerMode) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeTriggerMode = mode) }
        }
    }

    fun setEdgeThicknessDp(dp: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeThicknessDp = dp.coerceIn(1.0f, 8.0f)) }
        }
    }

    fun setEdgeCornerRadiusDp(dp: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeCornerRadiusDp = dp.coerceIn(0f, 48f)) }
        }
    }

    fun setEdgeGlowBlurDp(dp: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeGlowBlurDp = dp.coerceIn(0f, 28f)) }
        }
    }

    fun setEdgeOpacity(opacity: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeOpacity = opacity.coerceIn(0.15f, 1.0f)) }
        }
    }

    fun setEdgePulseSensitivity(sensitivity: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgePulseSensitivity = sensitivity.coerceIn(0.4f, 2.5f)) }
        }
    }

    fun setEdgeSpeed(speed: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeSpeed = speed.coerceIn(0.3f, 2.5f)) }
        }
    }

    fun setEdgeColorTheme(theme: EdgeColorTheme) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(edgeColorTheme = theme) }
        }
    }

    fun setEdgeCustomColorArgb(colorArgb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeCustomColorArgb = colorArgb,
                    edgeColorTheme = EdgeColorTheme.CUSTOM
                )
            }
        }
    }

    fun setEdgeCustomStop2Argb(colorArgb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeCustomStop2Argb = colorArgb,
                    edgeColorTheme = EdgeColorTheme.CUSTOM
                )
            }
        }
    }

    fun setEdgeCustomStop3Argb(colorArgb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeCustomStop3Argb = colorArgb,
                    edgeColorTheme = EdgeColorTheme.CUSTOM
                )
            }
        }
    }

    fun setEdgeUseThreeStops(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeUseThreeStops = enabled,
                    edgeColorTheme = EdgeColorTheme.CUSTOM
                )
            }
        }
    }

    fun setEdgeBassColorArgb(colorArgb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeBassColorArgb = colorArgb,
                    edgeColorTheme = EdgeColorTheme.SPLIT_BASS_VOCAL
                )
            }
        }
    }

    fun setEdgeVocalColorArgb(colorArgb: Long) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(
                    edgeVocalColorArgb = colorArgb,
                    edgeColorTheme = EdgeColorTheme.SPLIT_BASS_VOCAL
                )
            }
        }
    }

    fun setCallClarityEnabled(enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            repo.updateConfig { it.copy(callClarityEnabled = enabled) }
            _bannerMessage.value = if (enabled) {
                "Call Clarity & Voice Boost ON (auto-switches during phone/VoIP calls)"
            } else {
                "Call Clarity & Voice Boost OFF"
            }
        }
    }

    fun setUiSoundsEnabled(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(uiSoundsEnabled = enabled) }
        }
    }

    fun setAutoPreviewOnPresetTap(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(autoPreviewOnPresetTap = enabled) }
        }
    }

    fun playUiTap(view: View?) {
        app.uiSoundController.playTap(view, repo.configFlow.value.uiSoundsEnabled)
    }

    fun triggerPresetPreview() {
        app.ensureSessionActive()
        app.uiSoundController.triggerPreview(app.dspEngine)
    }

    fun stopPresetPreview() {
        app.uiSoundController.stopPreview(app.dspEngine)
    }

    override fun onCleared() {
        app.uiSoundController.stopPreview(app.dspEngine)
        super.onCleared()
    }

    fun setBandGain(index: Int, gainDb: Float) {
        _selectedBandIndex.value = index.coerceIn(0, 9)
        viewModelScope.launch {
            repo.updateBand(index = index, gainDb = gainDb)
        }
    }

    fun setBandQFactor(index: Int, qFactor: Float) {
        viewModelScope.launch {
            repo.updateBand(index = index, qFactor = qFactor)
        }
    }

    fun resetAllBandsFlat() {
        viewModelScope.launch {
            repo.resetBandsFlat()
            _bannerMessage.value = "All 10 bands reset to 0.0 dB flat"
        }
    }

    fun setPreampDb(preampDb: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(preampDb = preampDb, autoGenrePresetMode = false, isModifiedFromPreset = true) }
        }
    }

    fun setAutoPreamp(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(autoPreamp = enabled) }
        }
    }

    fun setLimiterEnabled(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(limiterEnabled = enabled) }
        }
    }

    fun setMbcEnabled(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(mbcEnabled = enabled) }
        }
    }

    fun setBassBoostPercent(percent: Float) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(bassBoostPercent = percent.coerceIn(0f, 100f), autoGenrePresetMode = false, isModifiedFromPreset = true)
            }
        }
    }

    fun setVirtualizerPercent(percent: Float) {
        viewModelScope.launch {
            repo.updateConfig {
                it.copy(virtualizerPercent = percent.coerceIn(0f, 100f), autoGenrePresetMode = false, isModifiedFromPreset = true)
            }
        }
    }

    fun setAutoEqProfile(profileId: String?) {
        viewModelScope.launch {
            app.ensureSessionActive()
            val out = app.deviceMonitor.currentOutput.value
            val resolved = AutoEqDatabase.profileForId(profileId)
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(autoEqProfileId = resolved?.id), out)
            }
            _bannerMessage.value = if (resolved != null) {
                "AutoEQ Calibration: ${resolved.brand} ${resolved.model}"
            } else {
                "AutoEQ Headphone Calibration cleared"
            }
        }
    }

    fun setBinaural3dEnabled(enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(binaural3dEnabled = enabled), out)
            }
            _bannerMessage.value = if (enabled) {
                "3D Binaural Virtual Surround ON"
            } else {
                "3D Binaural Virtual Surround OFF"
            }
        }
    }

    fun setBinauralRoomSizePercent(percent: Float) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(binauralRoomSizePercent = percent.coerceIn(0f, 100f)), out)
            }
        }
    }

    fun setBinauralSurroundIntensityPercent(percent: Float) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(binauralSurroundIntensityPercent = percent.coerceIn(0f, 100f)), out)
            }
        }
    }

    fun setSubBassPunchPercent(percent: Float) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(subBassPunchPercent = percent.coerceIn(0f, 100f)), out)
            }
        }
    }

    fun setFidelityEnhancerPercent(percent: Float) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(fidelityEnhancerPercent = percent.coerceIn(0f, 100f)), out)
            }
        }
    }

    fun setNightModeEnabled(enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            val out = app.deviceMonitor.currentOutput.value
            repo.updateConfig { current ->
                repo.withSavedDeviceMemory(current.copy(nightModeEnabled = enabled), out)
            }
            _bannerMessage.value = if (enabled) {
                "Night Mode Dialogue Compressor ON (-24 dBFS 4:1 + makeup gain)"
            } else {
                "Night Mode OFF"
            }
        }
    }

    fun setOrbit3dEnabled(enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            repo.updateConfig { it.copy(orbit3dEnabled = enabled) }
            _bannerMessage.value = if (enabled) {
                "8D / 3D Ear-to-Ear Orbit Audio ON"
            } else {
                "8D / 3D Orbit Audio OFF"
            }
        }
    }

    fun setOrbit3dSpeedHz(speedHz: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(orbit3dSpeedHz = speedHz.coerceIn(0.05f, 0.50f)) }
        }
    }

    fun setOrbit3dDepthPercent(depthPercent: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(orbit3dDepthPercent = depthPercent.coerceIn(15f, 100f)) }
        }
    }

    fun setStereoBalance(balance: Float) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(stereoBalance = balance.coerceIn(-100f, 100f)) }
        }
    }

    fun setStageMode(mode: EqStageMode) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(stageMode = mode, autoGenrePresetMode = false, isModifiedFromPreset = true) }
        }
    }

    fun setAutoDeviceSwitch(enabled: Boolean) {
        viewModelScope.launch {
            repo.updateConfig { it.copy(autoDeviceSwitch = enabled) }
        }
    }

    fun setAutoGenrePresetMode(enabled: Boolean) {
        viewModelScope.launch {
            app.ensureSessionActive()
            app.autoPresetClassifier.reset()
            app.dspEngine.clearAdaptiveBandOffsets()
            repo.updateConfig { it.copy(autoGenrePresetMode = enabled) }
            _bannerMessage.value = if (enabled) {
                "Smart Auto Preset ON — matching 8 genres in real time"
            } else {
                "Smart Auto Preset OFF — manual/preset profile active"
            }
        }
    }

    fun completeOnboarding() {
        viewModelScope.launch {
            repo.setOnboardingCompleted(true)
        }
    }

    fun selectPreset(presetId: String) {
        viewModelScope.launch {
            app.uiSoundController.stopPreview(app.dspEngine)
            val out = app.deviceMonitor.currentOutput.value
            repo.applyPreset(presetId, out)
            app.ensureSessionActive()
            val cfg = repo.configFlow.value
            app.dspEngine.applyConfig(cfg)
            app.visualizerEngine.onConfigChanged(cfg)
            EquiliserDspService.ensureRunning(app, cfg.permanentBackgroundMode)

            val am = app.getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
            val musicAlreadyPlaying = runCatching { am?.isMusicActive == true }.getOrDefault(false)
            if (cfg.autoPreviewOnPresetTap &&
                !musicAlreadyPlaying &&
                presetId != BuiltInPresets.CALL_VOICE_PRESET_ID
            ) {
                app.uiSoundController.triggerPreview(app.dspEngine)
            }
        }
    }

    fun saveAsCustomPreset(name: String) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            val created = repo.saveCustomPreset(name = name, currentOutput = out)
            _bannerMessage.value = "Saved preset '${created.name}'"
        }
    }

    fun renamePreset(presetId: String, newName: String) {
        viewModelScope.launch {
            repo.renameCustomPreset(presetId, newName)
            _bannerMessage.value = "Preset renamed"
        }
    }

    fun duplicatePreset(presetId: String) {
        viewModelScope.launch {
            val out = app.deviceMonitor.currentOutput.value
            repo.duplicatePreset(presetId, out)
            _bannerMessage.value = "Duplicated preset to Custom list"
        }
    }

    fun deletePreset(presetId: String) {
        viewModelScope.launch {
            repo.deleteCustomPreset(presetId)
            _bannerMessage.value = "Deleted custom preset"
        }
    }

    fun dismissDolbyAlert() {
        viewModelScope.launch {
            repo.updateConfig { it.copy(dolbyAlertDismissed = true) }
        }
    }

    fun importAutoEqFromText(rawText: String, nameHint: String) {
        viewModelScope.launch {
            val parsed = withContext(Dispatchers.Default) {
                AutoEqParser.parseAutoEqText(rawText, nameHint)
            }
            parsed.onSuccess { preset ->
                repo.addImportedPreset(preset, app.deviceMonitor.currentOutput.value)
                _bannerMessage.value = "Imported AutoEQ preset '${preset.name}'"
            }.onFailure { err ->
                _bannerMessage.value = "Import failed: ${err.message}"
            }
        }
    }

    fun importAutoEqFromUri(context: Context, uri: Uri) {
        viewModelScope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching {
                    val fileName = uri.lastPathSegment
                        ?.substringAfterLast('/')
                        ?.substringAfterLast(':')
                        ?.removeSuffix(".txt")
                        ?: "AutoEQ Profile"
                    val content = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use {
                        it.readText()
                    } ?: throw IllegalArgumentException("Unable to read selected file")
                    fileName to content
                }
            }
            result.onSuccess { (fileName, content) ->
                importAutoEqFromText(content, fileName)
            }.onFailure { err ->
                _bannerMessage.value = "Could not open file: ${err.message}"
            }
        }
    }

    fun exportJsonBackupToUri(context: Context, uri: Uri) {
        viewModelScope.launch {
            val json = repo.exportBackupJson()
            val writeResult = withContext(Dispatchers.IO) {
                runCatching {
                    context.contentResolver.openOutputStream(uri)?.bufferedWriter()?.use { writer ->
                        writer.write(json)
                    } ?: throw IllegalStateException("Cannot write to destination")
                }
            }
            writeResult.onSuccess {
                _bannerMessage.value = "Backup exported successfully"
            }.onFailure { err ->
                _bannerMessage.value = "Export failed: ${err.message}"
            }
        }
    }

    fun importJsonBackupFromUri(context: Context, uri: Uri) {
        viewModelScope.launch {
            val readResult = withContext(Dispatchers.IO) {
                runCatching {
                    context.contentResolver.openInputStream(uri)?.bufferedReader()?.use {
                        it.readText()
                    } ?: throw IllegalStateException("Cannot read backup file")
                }
            }
            readResult.onSuccess { rawJson ->
                repo.importBackupJson(rawJson).onSuccess { count ->
                    _bannerMessage.value = "Restored backup ($count custom preset(s))"
                }.onFailure { err ->
                    _bannerMessage.value = "Invalid JSON backup: ${err.message}"
                }
            }.onFailure { err ->
                _bannerMessage.value = "Restore failed: ${err.message}"
            }
        }
    }

    fun exportActiveGraphicEqText(): String {
        val st = uiState.value
        val tempPreset = EqPreset(
            id = "export",
            name = st.activePreset?.name ?: "Custom",
            subtitle = "",
            category = "Custom",
            isBuiltIn = false,
            bands = st.config.bands
        )
        return AutoEqParser.exportGraphicEqText(tempPreset)
    }
}
