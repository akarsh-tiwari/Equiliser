package com.equiliser.dsp.model

import kotlin.math.roundToInt

object DspConstants {
    val ISO_FREQUENCIES = floatArrayOf(
        31f, 62f, 125f, 250f, 500f, 1000f, 2000f, 4000f, 8000f, 16000f
    )

    val ISO_SHORT_LABELS = listOf(
        "31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"
    )

    val ISO_FULL_LABELS = listOf(
        "31 Hz", "62 Hz", "125 Hz", "250 Hz", "500 Hz",
        "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"
    )

    const val MIN_BAND_GAIN_DB = -12.0f
    const val MAX_BAND_GAIN_DB = 12.0f
    const val MIN_Q_FACTOR = 0.5f
    const val MAX_Q_FACTOR = 4.0f
    const val DEFAULT_Q_FACTOR = 1.41f

    const val MIN_PREAMP_DB = -15.0f
    const val MAX_PREAMP_DB = 15.0f

    const val LIMITER_THRESHOLD_DBFS = -0.1f
    const val LIMITER_ATTACK_MS = 1.0f
    const val LIMITER_RELEASE_MS = 60.0f
    const val LIMITER_RATIO = 10.0f

    const val PRE_EQ_BAND_COUNT = 32
    const val POST_EQ_BAND_COUNT = 64
    const val MBC_BAND_COUNT = 4

    const val VISUALIZER_BIN_COUNT = 32
    const val VISUALIZER_WAVE_POINTS = 64
}

enum class EqStageMode(val title: String, val subtitle: String) {
    DUAL_PRE_POST(
        title = "Pre + Post Hybrid",
        subtitle = "35% Pre-EQ warmth + sub-bass shelf, 65% Post-EQ precision before -0.1 dBFS limiter"
    ),
    POST_EQ_ONLY(
        title = "Post-EQ Linear",
        subtitle = "100% clean parametric sculpting in 64-band Post-EQ stage"
    ),
    PRE_EQ_ONLY(
        title = "Pre-EQ Dynamic",
        subtitle = "100% Pre-EQ shaping feeding multi-band compressor & brickwall limiter"
    )
}

enum class VisualizerStyle(val title: String, val shortLabel: String) {
    CLASSIC_BARS("Dynamic Frequency Bars", "Freq Bars"),
    CIRCULAR_HALO("Circular Radial Pulse", "Radial Pulse"),
    BEZIER_FLUID_WAVE("Layered Fluid Waveform", "Fluid Wave"),
    MIRROR_SYMMETRICAL("Mirror Symmetrical Spectrum", "Mirror Spec"),
    RETRO_LED_VU("LED Studio VU Matrix", "LED Matrix"),
    SUB_BASS_EARTHQUAKE("Sub-Bass Earthquake Wave", "Bass Quake"),
    PARTICLE_STARBURST("Particle Starburst", "Starburst"),
    MINIMAL_VOCAL_LINE("Minimalist Vocal Line", "Vocal Line")
}

enum class VisualizerPalette(val title: String) {
    MATCH_THEME("Match Background Theme"),
    CYAN_EMERALD("Cyan / Emerald"),
    NEON_PURPLE_PINK("Neon Purple / Pink"),
    FIRE_GOLD("Fire Gold"),
    ADAPTIVE_ACCENT("Adaptive Accent")
}

enum class EdgeTriggerMode(val title: String, val shortLabel: String) {
    FULL_SPECTRUM("Both (Bass + Vocals)", "Both"),
    BASS_ONLY("Bass Only (20–150 Hz)", "Bass Only"),
    VOCALS_ONLY("Vocals Only (1–8 kHz)", "Vocals Only")
}

enum class EdgeColorTheme(val title: String) {
    ADAPTIVE_THEME("Match Theme"),
    CYBER_CYAN("Cyber Cyan"),
    RGB_SPECTRUM("RGB Flow"),
    BASS_RED_GOLD("Bass Crimson-Gold"),
    AMOLED_WHITE("AMOLED Pure White"),
    CUSTOM("Custom Multi-Stop"),
    SPLIT_BASS_VOCAL("Bass vs Vocal Split")
}

enum class AppBackgroundTheme(
    val title: String,
    val shortLabel: String,
    val subtitle: String
) {
    AMOLED_PITCH_BLACK(
        title = "Pure AMOLED Pitch Black",
        shortLabel = "AMOLED #000",
        subtitle = "Zero-glow #000000 OLED battery saver"
    ),
    FROSTED_TRANSLUCENT_GLASS(
        title = "Frosted Translucent Glass",
        shortLabel = "Frosted Glass",
        subtitle = "macOS-style translucent blur glassmorphism"
    ),
    MIDNIGHT_CYBERPUNK_NEON(
        title = "Midnight Cyberpunk Neon",
        shortLabel = "Cyberpunk",
        subtitle = "Deep neon violet-magenta reactive gradient"
    ),
    WARM_STUDIO_AMBER(
        title = "Warm Studio Amber / Vinyl",
        shortLabel = "Studio Amber",
        subtitle = "Analog vacuum-tube gold & warm walnut dark"
    ),
    MINIMALIST_LIGHT_SILVER(
        title = "Minimalist Light / Clean Silver",
        shortLabel = "Clean Silver",
        subtitle = "Crisp daylight studio silver & macOS blue"
    ),
    CUSTOM_GRADIENT(
        title = "Custom Gradient & Solid",
        shortLabel = "Custom",
        subtitle = "User-picked background gradient/solid + accent"
    )
}

enum class OutputDeviceProfile(
    val key: String,
    val displayName: String,
    val defaultPresetId: String
) {
    SPEAKER(
        key = "SPEAKER",
        displayName = "Phone Speaker",
        defaultPresetId = "dolby_cinema_pro"
    ),
    WIRED_HEADPHONES(
        key = "WIRED_HEADPHONES",
        displayName = "Wired 3.5mm / DAC",
        defaultPresetId = "harman_over_ear_2018"
    ),
    BLUETOOTH(
        key = "BLUETOOTH",
        displayName = "Bluetooth Audio",
        defaultPresetId = "harman_ie_tws"
    );

    companion object {
        fun fromKey(key: String?): OutputDeviceProfile {
            return entries.firstOrNull { it.key == key } ?: SPEAKER
        }
    }
}

data class EqBandConfig(
    val index: Int,
    val frequencyHz: Float,
    val gainDb: Float = 0.0f,
    val qFactor: Float = DspConstants.DEFAULT_Q_FACTOR,
    val enabled: Boolean = true
) {
    fun clamped(): EqBandConfig = copy(
        gainDb = ((gainDb.coerceIn(DspConstants.MIN_BAND_GAIN_DB, DspConstants.MAX_BAND_GAIN_DB) * 10f).roundToInt()) / 10f,
        qFactor = ((qFactor.coerceIn(DspConstants.MIN_Q_FACTOR, DspConstants.MAX_Q_FACTOR) * 100f).roundToInt()) / 100f
    )
}

data class EqPreset(
    val id: String,
    val name: String,
    val subtitle: String,
    val category: String,
    val isBuiltIn: Boolean,
    val bands: List<EqBandConfig>,
    val preampDb: Float = 0.0f,
    val autoPreamp: Boolean = true,
    val bassBoostPercent: Float = 0.0f,
    val virtualizerPercent: Float = 0.0f,
    val orbit3dEnabled: Boolean = false,
    val orbit3dSpeedHz: Float = 0.14f,
    val orbit3dDepthPercent: Float = 80.0f,
    val stereoBalance: Float = 0.0f,
    val limiterEnabled: Boolean = true,
    val stageMode: EqStageMode = EqStageMode.DUAL_PRE_POST
)

data class ConnectedAudioOutput(
    val profile: OutputDeviceProfile = OutputDeviceProfile.SPEAKER,
    val deviceName: String = "Moto Stereo Speaker"
)

data class ActiveSessionInfo(
    val sessionId: Int,
    val packageName: String,
    val isGlobalMix: Boolean,
    val attachedAtMs: Long = System.currentTimeMillis()
)

data class DolbyConflictStatus(
    val isDetected: Boolean = false,
    val packageName: String? = null,
    val label: String = "Dolby Atmos",
    val details: String = ""
)

class VisualizerFrame(
    val spectrum: FloatArray = FloatArray(DspConstants.VISUALIZER_BIN_COUNT),
    val peakHold: FloatArray = FloatArray(DspConstants.VISUALIZER_BIN_COUNT),
    val waveform: FloatArray = FloatArray(DspConstants.VISUALIZER_WAVE_POINTS),
    val subBassLevel: Float = 0f,
    val vocalMidLevel: Float = 0f,
    val highShimmerLevel: Float = 0f,
    val overallRms: Float = 0f,
    val isAudioActive: Boolean = false,
    val isUsingFallbackSynthesis: Boolean = false,
    val phaseRad: Float = 0f,
    val frameTimestampNs: Long = 0L
)

data class PersistedDspConfig(
    val dspEnabled: Boolean = true,
    val attachGlobalMix: Boolean = true,
    val activePresetId: String = "harman_over_ear_2018",
    val isModifiedFromPreset: Boolean = false,
    val bands: List<EqBandConfig> = defaultFlatBands(),
    val preampDb: Float = 0.0f,
    val autoPreamp: Boolean = true,
    val bassBoostPercent: Float = 0.0f,
    val virtualizerPercent: Float = 0.0f,
    val orbit3dEnabled: Boolean = false,
    val orbit3dSpeedHz: Float = 0.14f,
    val orbit3dDepthPercent: Float = 80.0f,
    val stereoBalance: Float = 0.0f,
    val limiterEnabled: Boolean = true,
    val mbcEnabled: Boolean = true,
    val stageMode: EqStageMode = EqStageMode.DUAL_PRE_POST,
    val permanentBackgroundMode: Boolean = true,
    val ultraLowBatteryMode: Boolean = true,
    val callClarityEnabled: Boolean = false,
    val uiSoundsEnabled: Boolean = true,
    val autoPreviewOnPresetTap: Boolean = true,
    val stealthNotificationMode: Boolean = true,
    val backgroundTheme: AppBackgroundTheme = AppBackgroundTheme.AMOLED_PITCH_BLACK,
    val customBackgroundPrimaryArgb: Long = 0xFF0A101DL,
    val customBackgroundSecondaryArgb: Long = 0xFF1A0B2EL,
    val customBackgroundSolidOnly: Boolean = false,
    val customThemeAccentArgb: Long = 0xFF00E5FFL,
    val visualizerEnabled: Boolean = true,
    val visualizerStyle: VisualizerStyle = VisualizerStyle.CLASSIC_BARS,
    val visualizerPalette: VisualizerPalette = VisualizerPalette.MATCH_THEME,
    val visualizerSensitivity: Float = 1.15f,
    val visualizerSmoothing: Float = 0.55f,
    val edgeLightingEnabled: Boolean = false,
    val edgeOverlayOverOtherApps: Boolean = false,
    val edgeTriggerMode: EdgeTriggerMode = EdgeTriggerMode.FULL_SPECTRUM,
    val edgeThicknessDp: Float = 2.6f,
    val edgeCornerRadiusDp: Float = 0.0f,
    val edgeGlowBlurDp: Float = 12.0f,
    val edgeOpacity: Float = 0.85f,
    val edgePulseSensitivity: Float = 1.15f,
    val edgeSpeed: Float = 1.0f,
    val edgeColorTheme: EdgeColorTheme = EdgeColorTheme.ADAPTIVE_THEME,
    val edgeCustomColorArgb: Long = 0xFF00E5FFL,
    val edgeCustomStop2Argb: Long = 0xFFFF2E93L,
    val edgeCustomStop3Argb: Long = 0xFF00E676L,
    val edgeUseThreeStops: Boolean = true,
    val edgeBassColorArgb: Long = 0xFFFF1744L,
    val edgeVocalColorArgb: Long = 0xFF00E5FFL,
    val autoDeviceSwitch: Boolean = true,
    val autoGenrePresetMode: Boolean = false,
    val devicePresetMap: Map<String, String> = mapOf(
        OutputDeviceProfile.SPEAKER.key to OutputDeviceProfile.SPEAKER.defaultPresetId,
        OutputDeviceProfile.WIRED_HEADPHONES.key to OutputDeviceProfile.WIRED_HEADPHONES.defaultPresetId,
        OutputDeviceProfile.BLUETOOTH.key to OutputDeviceProfile.BLUETOOTH.defaultPresetId
    ),
    val customPresets: List<EqPreset> = emptyList(),
    val dolbyAlertDismissed: Boolean = false,
    val binaural3dEnabled: Boolean = false,
    val binauralRoomSizePercent: Float = 40.0f,
    val binauralSurroundIntensityPercent: Float = 60.0f,
    val subBassPunchPercent: Float = 0.0f,
    val fidelityEnhancerPercent: Float = 0.0f,
    val nightModeEnabled: Boolean = false,
    val autoEqProfileId: String? = null
) {
    companion object {
        fun defaultFlatBands(): List<EqBandConfig> =
            DspConstants.ISO_FREQUENCIES.mapIndexed { idx, freq ->
                EqBandConfig(
                    index = idx,
                    frequencyHz = freq,
                    gainDb = 0.0f,
                    qFactor = DspConstants.DEFAULT_Q_FACTOR,
                    enabled = true
                )
            }
    }
}

data class EquiliserBackupPayload(
    val version: Int = 4,
    val exportedAtEpochMs: Long = System.currentTimeMillis(),
    val activePresetId: String,
    val autoDeviceSwitch: Boolean,
    val devicePresetMap: Map<String, String>,
    val customPresets: List<EqPreset>,
    val currentConfig: PersistedDspConfig
)
