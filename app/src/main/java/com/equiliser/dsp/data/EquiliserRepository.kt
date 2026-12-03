package com.equiliser.dsp.data

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import com.equiliser.dsp.model.AppBackgroundTheme
import com.equiliser.dsp.model.EdgeColorTheme
import com.equiliser.dsp.model.EdgeTriggerMode
import com.equiliser.dsp.model.EqPreset
import com.equiliser.dsp.model.EqStageMode
import com.equiliser.dsp.model.EquiliserBackupPayload
import com.equiliser.dsp.model.OutputDeviceProfile
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.model.VisualizerPalette
import com.equiliser.dsp.model.VisualizerStyle
import com.equiliser.dsp.preset.BuiltInPresets
import com.equiliser.dsp.security.EncryptedPreferenceVault
import com.google.gson.Gson
import com.google.gson.GsonBuilder
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import java.util.UUID

private val Context.equiliserDataStore: DataStore<Preferences> by androidx.datastore.preferences.preferencesDataStore(
    name = "equiliser_dsp_prefs"
)

class EquiliserRepository(private val appContext: Context) {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val gson: Gson = GsonBuilder().serializeNulls().create()
    private val prettyGson: Gson = GsonBuilder().setPrettyPrinting().create()

    private object Keys {
        val ENCRYPTED_CONFIG_V4 = stringPreferencesKey("encrypted_dsp_config_v4")
        val CONFIG_V3_JSON = stringPreferencesKey("persisted_dsp_config_v3")
        val CONFIG_JSON = stringPreferencesKey("persisted_dsp_config_v2")
        val LEGACY_CONFIG_JSON = stringPreferencesKey("persisted_dsp_config_v1")
    }

    private fun defaultInitialConfig(): PersistedDspConfig {
        val harman = BuiltInPresets.findById("harman_over_ear_2018") ?: BuiltInPresets.ALL.first()
        return PersistedDspConfig(
            dspEnabled = true,
            attachGlobalMix = true,
            activePresetId = harman.id,
            isModifiedFromPreset = false,
            bands = harman.bands,
            preampDb = harman.preampDb,
            autoPreamp = harman.autoPreamp,
            bassBoostPercent = harman.bassBoostPercent,
            virtualizerPercent = harman.virtualizerPercent,
            limiterEnabled = harman.limiterEnabled,
            mbcEnabled = true,
            stageMode = harman.stageMode,
            permanentBackgroundMode = true,
            ultraLowBatteryMode = true,
            stealthNotificationMode = true,
            backgroundTheme = AppBackgroundTheme.AMOLED_PITCH_BLACK,
            customBackgroundPrimaryArgb = 0xFF0A101DL,
            customBackgroundSecondaryArgb = 0xFF1A0B2EL,
            customBackgroundSolidOnly = false,
            customThemeAccentArgb = 0xFF00E5FFL,
            visualizerEnabled = true,
            visualizerStyle = VisualizerStyle.CLASSIC_BARS,
            visualizerPalette = VisualizerPalette.MATCH_THEME,
            visualizerSensitivity = 1.15f,
            visualizerSmoothing = 0.55f,
            edgeLightingEnabled = false,
            edgeOverlayOverOtherApps = false,
            edgeTriggerMode = EdgeTriggerMode.FULL_SPECTRUM,
            edgeThicknessDp = 2.6f,
            edgeGlowBlurDp = 12.0f,
            edgeOpacity = 0.85f,
            edgeSpeed = 1.0f,
            edgeColorTheme = EdgeColorTheme.ADAPTIVE_THEME,
            edgeCustomColorArgb = 0xFF00E5FFL
        )
    }

    val configFlow: StateFlow<PersistedDspConfig> = appContext.equiliserDataStore.data
        .map { prefs ->
            val v4Decrypted = EncryptedPreferenceVault.decrypt(prefs[Keys.ENCRYPTED_CONFIG_V4])
            val v3Raw = prefs[Keys.CONFIG_V3_JSON]
            val raw = v4Decrypted ?: v3Raw ?: prefs[Keys.CONFIG_JSON] ?: prefs[Keys.LEGACY_CONFIG_JSON]
            if (raw.isNullOrBlank()) {
                defaultInitialConfig()
            } else {
                runCatching {
                    val parsed = sanitizeConfig(gson.fromJson(raw, PersistedDspConfig::class.java))
                    if (v4Decrypted == null && v3Raw == null) {
                        parsed.copy(
                            permanentBackgroundMode = true,
                            ultraLowBatteryMode = true
                        )
                    } else {
                        parsed
                    }
                }.getOrElse { defaultInitialConfig() }
            }
        }
        .stateIn(
            scope = scope,
            started = SharingStarted.Eagerly,
            initialValue = defaultInitialConfig()
        )

    @Suppress("SENSELESS_COMPARISON")
    private fun sanitizeConfig(cfg: PersistedDspConfig?): PersistedDspConfig {
        if (cfg == null) return defaultInitialConfig()
        val cleanBands = if (cfg.bands != null && cfg.bands.size == 10) {
            cfg.bands.mapIndexed { idx, b ->
                b.copy(index = idx).clamped()
            }
        } else {
            PersistedDspConfig.defaultFlatBands()
        }
        val rawMap = cfg.devicePresetMap ?: emptyMap()
        val migratedMap = rawMap.mapValues { (_, v) -> BuiltInPresets.resolveCanonicalId(v) }
        val mergedDeviceMap = mapOf(
            OutputDeviceProfile.SPEAKER.key to OutputDeviceProfile.SPEAKER.defaultPresetId,
            OutputDeviceProfile.WIRED_HEADPHONES.key to OutputDeviceProfile.WIRED_HEADPHONES.defaultPresetId,
            OutputDeviceProfile.BLUETOOTH.key to OutputDeviceProfile.BLUETOOTH.defaultPresetId
        ) + migratedMap

        val canonicalActiveId = BuiltInPresets.resolveCanonicalId(
            if (cfg.activePresetId.isNullOrBlank()) "harman_over_ear_2018" else cfg.activePresetId
        )

        val cleanSens = if (cfg.visualizerSensitivity <= 0.05f) 1.15f else cfg.visualizerSensitivity.coerceIn(0.4f, 2.5f)
        val cleanSmooth = if (cfg.visualizerSmoothing <= 0.05f) 0.55f else cfg.visualizerSmoothing.coerceIn(0.15f, 0.85f)
        val cleanThick = if (cfg.edgeThicknessDp <= 0.2f) 2.6f else cfg.edgeThicknessDp.coerceIn(1.0f, 8.0f)
        val cleanCorner = cfg.edgeCornerRadiusDp.coerceIn(0.0f, 48.0f)
        val cleanBlur = if (cfg.edgeGlowBlurDp < 0f) 12.0f else cfg.edgeGlowBlurDp.coerceIn(0.0f, 28.0f)
        val cleanOpacity = if (cfg.edgeOpacity <= 0.05f) 0.85f else cfg.edgeOpacity.coerceIn(0.15f, 1.0f)
        val cleanPulseSens = if (cfg.edgePulseSensitivity <= 0.05f) 1.15f else cfg.edgePulseSensitivity.coerceIn(0.4f, 2.5f)
        val cleanSpeed = if (cfg.edgeSpeed <= 0.05f) 1.0f else cfg.edgeSpeed.coerceIn(0.3f, 2.5f)
        val cleanCustomColor = if (cfg.edgeCustomColorArgb == 0L) 0xFF00E5FFL else cfg.edgeCustomColorArgb
        val cleanCustomStop2 = if (cfg.edgeCustomStop2Argb == 0L) 0xFFFF2E93L else cfg.edgeCustomStop2Argb
        val cleanCustomStop3 = if (cfg.edgeCustomStop3Argb == 0L) 0xFF00E676L else cfg.edgeCustomStop3Argb
        val cleanBassColor = if (cfg.edgeBassColorArgb == 0L) 0xFFFF1744L else cfg.edgeBassColorArgb
        val cleanVocalColor = if (cfg.edgeVocalColorArgb == 0L) 0xFF00E5FFL else cfg.edgeVocalColorArgb
        val cleanBgPrimary = if (cfg.customBackgroundPrimaryArgb == 0L) 0xFF0A101DL else cfg.customBackgroundPrimaryArgb
        val cleanBgSecondary = if (cfg.customBackgroundSecondaryArgb == 0L) 0xFF1A0B2EL else cfg.customBackgroundSecondaryArgb
        val cleanThemeAccent = if (cfg.customThemeAccentArgb == 0L) 0xFF00E5FFL else cfg.customThemeAccentArgb
        val cleanOrbitSpeed = if (cfg.orbit3dSpeedHz <= 0.01f) 0.14f else cfg.orbit3dSpeedHz.coerceIn(0.05f, 0.50f)
        val cleanOrbitDepth = if (cfg.orbit3dDepthPercent <= 1f) 80f else cfg.orbit3dDepthPercent.coerceIn(15f, 100f)
        val cleanBalance = cfg.stereoBalance.coerceIn(-100f, 100f)

        return cfg.copy(
            activePresetId = canonicalActiveId,
            bands = cleanBands,
            orbit3dSpeedHz = cleanOrbitSpeed,
            orbit3dDepthPercent = cleanOrbitDepth,
            stereoBalance = cleanBalance,
            customPresets = cfg.customPresets ?: emptyList(),
            devicePresetMap = mergedDeviceMap,
            stageMode = cfg.stageMode ?: EqStageMode.DUAL_PRE_POST,
            backgroundTheme = cfg.backgroundTheme ?: AppBackgroundTheme.AMOLED_PITCH_BLACK,
            customBackgroundPrimaryArgb = cleanBgPrimary,
            customBackgroundSecondaryArgb = cleanBgSecondary,
            customThemeAccentArgb = cleanThemeAccent,
            visualizerStyle = cfg.visualizerStyle ?: VisualizerStyle.CLASSIC_BARS,
            visualizerPalette = cfg.visualizerPalette ?: VisualizerPalette.MATCH_THEME,
            visualizerSensitivity = cleanSens,
            visualizerSmoothing = cleanSmooth,
            edgeTriggerMode = cfg.edgeTriggerMode ?: EdgeTriggerMode.FULL_SPECTRUM,
            edgeThicknessDp = cleanThick,
            edgeCornerRadiusDp = cleanCorner,
            edgeGlowBlurDp = cleanBlur,
            edgeOpacity = cleanOpacity,
            edgePulseSensitivity = cleanPulseSens,
            edgeSpeed = cleanSpeed,
            edgeColorTheme = cfg.edgeColorTheme ?: EdgeColorTheme.ADAPTIVE_THEME,
            edgeCustomColorArgb = cleanCustomColor,
            edgeCustomStop2Argb = cleanCustomStop2,
            edgeCustomStop3Argb = cleanCustomStop3,
            edgeBassColorArgb = cleanBassColor,
            edgeVocalColorArgb = cleanVocalColor
        )
    }

    suspend fun updateConfig(transform: (PersistedDspConfig) -> PersistedDspConfig) {
        appContext.equiliserDataStore.edit { prefs ->
            val v4Decrypted = EncryptedPreferenceVault.decrypt(prefs[Keys.ENCRYPTED_CONFIG_V4])
            val v3Raw = prefs[Keys.CONFIG_V3_JSON]
            val currentRaw = v4Decrypted ?: v3Raw ?: prefs[Keys.CONFIG_JSON] ?: prefs[Keys.LEGACY_CONFIG_JSON]
            val current = if (currentRaw.isNullOrBlank()) {
                defaultInitialConfig()
            } else {
                runCatching {
                    val parsed = sanitizeConfig(gson.fromJson(currentRaw, PersistedDspConfig::class.java))
                    if (v4Decrypted == null && v3Raw == null) {
                        parsed.copy(permanentBackgroundMode = true, ultraLowBatteryMode = true)
                    } else {
                        parsed
                    }
                }.getOrElse { defaultInitialConfig() }
            }
            val updated = sanitizeConfig(transform(current))
            val encoded = gson.toJson(updated)
            prefs[Keys.ENCRYPTED_CONFIG_V4] = EncryptedPreferenceVault.encrypt(encoded)
            prefs.remove(Keys.CONFIG_V3_JSON)
            prefs.remove(Keys.CONFIG_JSON)
            prefs.remove(Keys.LEGACY_CONFIG_JSON)
        }
    }

    fun findPreset(presetId: String, customPresets: List<EqPreset>): EqPreset? {
        return BuiltInPresets.findById(presetId) ?: customPresets.firstOrNull { it.id == presetId }
    }

    suspend fun applyPreset(presetId: String, currentOutputProfile: OutputDeviceProfile?) {
        updateConfig { current ->
            val preset = findPreset(presetId, current.customPresets) ?: return@updateConfig current
            val updatedDeviceMap = if (currentOutputProfile != null) {
                current.devicePresetMap + (currentOutputProfile.key to preset.id)
            } else {
                current.devicePresetMap
            }
            current.copy(
                activePresetId = preset.id,
                autoGenrePresetMode = false,
                isModifiedFromPreset = false,
                bands = preset.bands.map { it.clamped() },
                preampDb = preset.preampDb,
                autoPreamp = preset.autoPreamp,
                bassBoostPercent = preset.bassBoostPercent,
                virtualizerPercent = preset.virtualizerPercent,
                limiterEnabled = preset.limiterEnabled,
                stageMode = preset.stageMode,
                devicePresetMap = updatedDeviceMap
            )
        }
    }

    suspend fun applyAutoDetectedPreset(presetId: String) {
        updateConfig { current ->
            if (!current.autoGenrePresetMode || !current.dspEnabled) return@updateConfig current
            val preset = findPreset(presetId, current.customPresets) ?: return@updateConfig current
            if (current.activePresetId == preset.id && !current.isModifiedFromPreset) {
                return@updateConfig current
            }
            current.copy(
                activePresetId = preset.id,
                isModifiedFromPreset = false,
                bands = preset.bands.map { it.clamped() },
                preampDb = preset.preampDb,
                autoPreamp = preset.autoPreamp,
                bassBoostPercent = preset.bassBoostPercent,
                virtualizerPercent = preset.virtualizerPercent,
                limiterEnabled = preset.limiterEnabled,
                stageMode = preset.stageMode
            )
        }
    }

    suspend fun onOutputDeviceChanged(profile: OutputDeviceProfile) {
        updateConfig { current ->
            if (!current.autoDeviceSwitch || current.autoGenrePresetMode) return@updateConfig current
            val targetId = current.devicePresetMap[profile.key] ?: profile.defaultPresetId
            val preset = findPreset(targetId, current.customPresets)
                ?: BuiltInPresets.findById(profile.defaultPresetId)
                ?: return@updateConfig current
            if (current.activePresetId == preset.id && !current.isModifiedFromPreset) {
                return@updateConfig current
            }
            current.copy(
                activePresetId = preset.id,
                isModifiedFromPreset = false,
                bands = preset.bands.map { it.clamped() },
                preampDb = preset.preampDb,
                autoPreamp = preset.autoPreamp,
                bassBoostPercent = preset.bassBoostPercent,
                virtualizerPercent = preset.virtualizerPercent,
                limiterEnabled = preset.limiterEnabled,
                stageMode = preset.stageMode
            )
        }
    }

    suspend fun updateBand(index: Int, gainDb: Float? = null, qFactor: Float? = null) {
        updateConfig { current ->
            val updatedBands = current.bands.mapIndexed { i, band ->
                if (i == index) {
                    band.copy(
                        gainDb = gainDb ?: band.gainDb,
                        qFactor = qFactor ?: band.qFactor
                    ).clamped()
                } else {
                    band
                }
            }
            current.copy(
                bands = updatedBands,
                autoGenrePresetMode = false,
                isModifiedFromPreset = true
            )
        }
    }

    suspend fun resetBandsFlat() {
        updateConfig { current ->
            current.copy(
                bands = PersistedDspConfig.defaultFlatBands(),
                autoGenrePresetMode = false,
                isModifiedFromPreset = true
            )
        }
    }

    suspend fun saveCustomPreset(
        name: String,
        subtitle: String = "User tuned custom 10-band DSP profile",
        currentOutputProfile: OutputDeviceProfile?
    ): EqPreset {
        val newId = "custom_" + UUID.randomUUID().toString().take(8)
        var createdPreset: EqPreset? = null
        updateConfig { current ->
            val preset = EqPreset(
                id = newId,
                name = name.trim().ifEmpty { "Custom Preset" },
                subtitle = subtitle,
                category = "Custom",
                isBuiltIn = false,
                bands = current.bands.map { it.clamped() },
                preampDb = current.preampDb,
                autoPreamp = current.autoPreamp,
                bassBoostPercent = current.bassBoostPercent,
                virtualizerPercent = current.virtualizerPercent,
                limiterEnabled = current.limiterEnabled,
                stageMode = current.stageMode
            )
            createdPreset = preset
            val updatedMap = if (currentOutputProfile != null) {
                current.devicePresetMap + (currentOutputProfile.key to preset.id)
            } else {
                current.devicePresetMap
            }
            current.copy(
                activePresetId = preset.id,
                isModifiedFromPreset = false,
                customPresets = current.customPresets + preset,
                devicePresetMap = updatedMap
            )
        }
        return createdPreset!!
    }

    suspend fun addImportedPreset(preset: EqPreset, currentOutputProfile: OutputDeviceProfile?) {
        updateConfig { current ->
            val updatedMap = if (currentOutputProfile != null) {
                current.devicePresetMap + (currentOutputProfile.key to preset.id)
            } else {
                current.devicePresetMap
            }
            current.copy(
                activePresetId = preset.id,
                isModifiedFromPreset = false,
                bands = preset.bands.map { it.clamped() },
                preampDb = preset.preampDb,
                autoPreamp = preset.autoPreamp,
                bassBoostPercent = preset.bassBoostPercent,
                virtualizerPercent = preset.virtualizerPercent,
                limiterEnabled = preset.limiterEnabled,
                stageMode = preset.stageMode,
                customPresets = current.customPresets + preset,
                devicePresetMap = updatedMap
            )
        }
    }

    suspend fun renameCustomPreset(presetId: String, newName: String) {
        val trimmed = newName.trim()
        if (trimmed.isEmpty()) return
        updateConfig { current ->
            current.copy(
                customPresets = current.customPresets.map { p ->
                    if (p.id == presetId && !p.isBuiltIn) p.copy(name = trimmed) else p
                }
            )
        }
    }

    suspend fun duplicatePreset(sourcePresetId: String, currentOutputProfile: OutputDeviceProfile?) {
        updateConfig { current ->
            val source = findPreset(sourcePresetId, current.customPresets) ?: return@updateConfig current
            val copyPreset = source.copy(
                id = "custom_" + UUID.randomUUID().toString().take(8),
                name = "${source.name} (Copy)",
                category = "Custom",
                isBuiltIn = false
            )
            val updatedMap = if (currentOutputProfile != null) {
                current.devicePresetMap + (currentOutputProfile.key to copyPreset.id)
            } else {
                current.devicePresetMap
            }
            current.copy(
                activePresetId = copyPreset.id,
                isModifiedFromPreset = false,
                customPresets = current.customPresets + copyPreset,
                devicePresetMap = updatedMap
            )
        }
    }

    suspend fun deleteCustomPreset(presetId: String) {
        updateConfig { current ->
            val remaining = current.customPresets.filterNot { it.id == presetId }
            val fallbackId = if (current.activePresetId == presetId) "harman_over_ear_2018" else current.activePresetId
            val fallbackPreset = findPreset(fallbackId, remaining) ?: BuiltInPresets.ALL.first()
            val cleanedDeviceMap = current.devicePresetMap.mapValues { (k, v) ->
                if (v == presetId) OutputDeviceProfile.fromKey(k).defaultPresetId else v
            }
            current.copy(
                activePresetId = fallbackPreset.id,
                isModifiedFromPreset = false,
                bands = if (current.activePresetId == presetId) fallbackPreset.bands else current.bands,
                customPresets = remaining,
                devicePresetMap = cleanedDeviceMap
            )
        }
    }

    fun exportBackupJson(): String {
        val current = configFlow.value
        val payload = EquiliserBackupPayload(
            version = 4,
            exportedAtEpochMs = System.currentTimeMillis(),
            activePresetId = current.activePresetId,
            autoDeviceSwitch = current.autoDeviceSwitch,
            devicePresetMap = current.devicePresetMap,
            customPresets = current.customPresets,
            currentConfig = current
        )
        return prettyGson.toJson(payload)
    }

    @Suppress("SENSELESS_COMPARISON")
    suspend fun importBackupJson(rawJson: String): Result<Int> {
        return runCatching {
            val parsed = gson.fromJson(rawJson, EquiliserBackupPayload::class.java)
                ?: throw IllegalArgumentException("Invalid JSON backup file")
            val incomingPresets = (parsed.customPresets ?: emptyList()).map { p ->
                p.copy(
                    isBuiltIn = false,
                    bands = if (p.bands != null && p.bands.size == 10) p.bands.map { it.clamped() } else PersistedDspConfig.defaultFlatBands()
                )
            }
            updateConfig { current ->
                val existingIds = current.customPresets.map { it.id }.toSet()
                val deduplicated = incomingPresets.filterNot { it.id in existingIds }
                val base = if (parsed.currentConfig != null) sanitizeConfig(parsed.currentConfig) else current
                base.copy(
                    customPresets = current.customPresets + deduplicated,
                    devicePresetMap = current.devicePresetMap + (parsed.devicePresetMap ?: emptyMap()),
                    autoDeviceSwitch = parsed.autoDeviceSwitch
                )
            }
            incomingPresets.size
        }
    }
}
