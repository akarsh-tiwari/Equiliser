@file:Suppress("DEPRECATION")

package com.equiliser.dsp.audio

import android.content.Context
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.Virtualizer
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.equiliser.dsp.model.ActiveSessionInfo
import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.model.PersistedDspConfig
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.roundToInt

/**
 * Low-latency, distortion-free Android AudioFX DSP Engine built on `DynamicsProcessing` (API 28+).
 *
 * Capabilities:
 * - Dual Audio Session Handling:
 *   1. Global Output Mix (`sessionId = 0`) for system-wide processing (YouTube, JioHotstar, Chrome, Reels).
 *   2. Dynamic Per-App Sessions (`sessionId > 0`) for Spotify, YT Music, Poweramp, Apple Music, etc.
 * - 32-Band Pre-EQ + 4-Band Audiophile Multi-Band Compressor (MBC) + 64-Band Post-EQ filterbank driven by
 *   exact 10-band Parametric Peaking Biquad math (Gain -12..+12 dB, Q-factor 0.5..4.0) + <90 Hz Sub-Bass Shelf.
 * - Master Preamp (-15..+15 dB) + Anti-Clipping Auto-Preamp + -0.1 dBFS Stereo-Linked Brickwall Limiter.
 * - Per-session Virtualizer / Stereo Widener.
 */
class DspEngineManager(context: Context) {

    companion object {
        private const val TAG = "EquiliserDspEngine"
        private const val GLOBAL_SESSION_ID = 0
        private const val EFFECT_PRIORITY = Int.MAX_VALUE
        private val MBC_CUTOFFS_HZ = floatArrayOf(120f, 600f, 4000f, 20000f)
    }

    private class SessionDspBundle(
        val sessionId: Int,
        var packageName: String,
        val dynamics: DynamicsProcessing,
        val preEq: DynamicsProcessing.Eq,
        val mbc: DynamicsProcessing.Mbc,
        val postEq: DynamicsProcessing.Eq,
        val virtualizer: Virtualizer?
    ) {
        fun releaseSafe() {
            runCatching {
                dynamics.enabled = false
                dynamics.release()
            }
            runCatching {
                virtualizer?.enabled = false
                virtualizer?.release()
            }
        }
    }

    private val appContext = context.applicationContext
    private val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())

    @OptIn(ExperimentalCoroutinesApi::class)
    private val dspDispatcher = Dispatchers.Default.limitedParallelism(1)
    private val dspScope = CoroutineScope(SupervisorJob() + dspDispatcher)

    private val preGrid = BiquadMath.dynamicsCutoffFrequencies(DspConstants.PRE_EQ_BAND_COUNT)
    private val preCenters: FloatArray = preGrid.first
    private val preCutoffs: FloatArray = preGrid.second

    private val postGrid = BiquadMath.dynamicsCutoffFrequencies(DspConstants.POST_EQ_BAND_COUNT)
    private val postCenters: FloatArray = postGrid.first
    private val postCutoffs: FloatArray = postGrid.second

    private val activeBundles = ConcurrentHashMap<Int, SessionDspBundle>()
    private val knownAppSessions = ConcurrentHashMap<Int, String>()

    @Volatile
    private var latestConfig: PersistedDspConfig = PersistedDspConfig()

    @Volatile
    private var sessionSuspended: Boolean = true

    private val _activeSessions = MutableStateFlow<List<ActiveSessionInfo>>(emptyList())
    val activeSessions: StateFlow<List<ActiveSessionInfo>> = _activeSessions.asStateFlow()

    private val _engineStatusMessage = MutableStateFlow("DSP Ready")
    val engineStatusMessage: StateFlow<String> = _engineStatusMessage.asStateFlow()

    private val _isAudioPlayingFlow = MutableStateFlow(false)
    val isAudioPlayingFlow: StateFlow<Boolean> = _isAudioPlayingFlow.asStateFlow()

    private var playbackCallbackRegistered = false

    private val playbackCallback = object : AudioManager.AudioPlaybackCallback() {
        override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>?) {
            if (sessionSuspended) return
            updatePlaybackState(configs)
            // One-shot delayed re-check (no polling loop) in case AudioFlinger updates isMusicActive slightly after player start
            mainHandler.postDelayed({
                if (!sessionSuspended) {
                    updatePlaybackState(null)
                }
            }, 140L)
        }
    }

    private fun updatePlaybackState(configs: List<AudioPlaybackConfiguration>?) {
        val activeNow = runCatching { audioManager.isMusicActive }.getOrDefault(false) ||
            (configs?.isNotEmpty() == true && runCatching { audioManager.isMusicActive }.getOrDefault(false))
        if (_isAudioPlayingFlow.value != activeNow) {
            _isAudioPlayingFlow.value = activeNow
        }
        dspScope.launch {
            if (!sessionSuspended) {
                reconcileSessionsInternal()
                if (latestConfig.dspEnabled) {
                    applyParametersToAllBundles(latestConfig)
                }
                publishSessionSnapshot()
            }
        }
    }

    fun startCallbacks() {
        if (!playbackCallbackRegistered) {
            playbackCallbackRegistered = true
            audioManager.registerAudioPlaybackCallback(playbackCallback, mainHandler)
        }
        _isAudioPlayingFlow.value = runCatching { audioManager.isMusicActive }.getOrDefault(false)
    }

    fun resumeSession(config: PersistedDspConfig) {
        latestConfig = config
        sessionSuspended = false
        startCallbacks()
        applyConfig(config)
    }

    fun stopAndReleaseAllImmediate() {
        sessionSuspended = true
        mainHandler.removeCallbacksAndMessages(null)
        _isAudioPlayingFlow.value = false
        if (playbackCallbackRegistered) {
            playbackCallbackRegistered = false
            runCatching { audioManager.unregisterAudioPlaybackCallback(playbackCallback) }
        }
        val snapshot = activeBundles.values.toList()
        activeBundles.clear()
        snapshot.forEach { it.releaseSafe() }
        _activeSessions.value = emptyList()
        _engineStatusMessage.value = "Stopped (Closed from Recents)"
        dspScope.launch {
            activeBundles.values.forEach { it.releaseSafe() }
            activeBundles.clear()
            publishSessionSnapshot()
        }
    }

    fun stopAndReleaseAll() {
        stopAndReleaseAllImmediate()
    }

    /**
     * Returns the best session ID for `android.media.audiofx.Visualizer` capture:
     * prefers global output mix (`0`), or falls back to the latest active app session if session 0 is unavailable.
     */
    fun preferredVisualizerSessionId(): Int {
        if (activeBundles.containsKey(GLOBAL_SESSION_ID)) return GLOBAL_SESSION_ID
        return knownAppSessions.keys.maxOrNull() ?: GLOBAL_SESSION_ID
    }

    fun onAppAudioSessionOpened(sessionId: Int, packageName: String?) {
        if (sessionId <= 0) return
        val pkg = packageName?.takeIf { it.isNotBlank() } ?: "media.session.$sessionId"
        knownAppSessions[sessionId] = pkg
        if (sessionSuspended) return
        dspScope.launch {
            if (!sessionSuspended && latestConfig.dspEnabled) {
                attachOrUpdateSessionInternal(sessionId, pkg)
                publishSessionSnapshot()
            }
        }
    }

    fun onAppAudioSessionClosed(sessionId: Int) {
        if (sessionId <= 0) return
        knownAppSessions.remove(sessionId)
        dspScope.launch {
            activeBundles.remove(sessionId)?.releaseSafe()
            publishSessionSnapshot()
        }
    }

    fun applyConfig(config: PersistedDspConfig) {
        latestConfig = config
        if (sessionSuspended) return
        dspScope.launch {
            if (sessionSuspended) return@launch
            reconcileSessionsInternal()
            if (config.dspEnabled) {
                applyParametersToAllBundles(config)
            }
            publishSessionSnapshot()
        }
    }

    private fun reconcileSessionsInternal() {
        if (sessionSuspended) {
            activeBundles.values.forEach { it.releaseSafe() }
            activeBundles.clear()
            _engineStatusMessage.value = "Stopped (Closed from Recents)"
            publishSessionSnapshot()
            return
        }
        val cfg = latestConfig
        if (!cfg.dspEnabled) {
            activeBundles.values.forEach { it.releaseSafe() }
            activeBundles.clear()
            _engineStatusMessage.value = "DSP Bypassed"
            publishSessionSnapshot()
            return
        }

        if (cfg.attachGlobalMix) {
            if (!activeBundles.containsKey(GLOBAL_SESSION_ID)) {
                attachOrUpdateSessionInternal(GLOBAL_SESSION_ID, "System Global Mix")
            }
        } else {
            activeBundles.remove(GLOBAL_SESSION_ID)?.releaseSafe()
        }

        for ((sessionId, pkg) in knownAppSessions.entries) {
            if (!activeBundles.containsKey(sessionId)) {
                attachOrUpdateSessionInternal(sessionId, pkg)
            } else {
                activeBundles[sessionId]?.packageName = pkg
            }
        }
    }

    private fun buildStudioMbc(enabled: Boolean): DynamicsProcessing.Mbc {
        val mbc = DynamicsProcessing.Mbc(true, enabled, DspConstants.MBC_BAND_COUNT)
        // Band 0 (<120 Hz): tight sub-bass punch control; Bands 1..3: transparent dynamic glue
        val attacksMs = floatArrayOf(8.0f, 12.0f, 10.0f, 6.0f)
        val releasesMs = floatArrayOf(95.0f, 110.0f, 90.0f, 75.0f)
        val ratios = floatArrayOf(1.65f, 1.35f, 1.35f, 1.45f)
        val thresholdsDb = floatArrayOf(-13.5f, -15.0f, -15.0f, -14.0f)
        val kneesDb = floatArrayOf(6.0f, 7.0f, 7.0f, 6.0f)
        val postGainsDb = floatArrayOf(0.6f, 0.2f, 0.3f, 0.3f)

        for (i in 0 until DspConstants.MBC_BAND_COUNT) {
            val band = DynamicsProcessing.MbcBand(
                enabled,
                MBC_CUTOFFS_HZ[i],
                attacksMs[i],
                releasesMs[i],
                ratios[i],
                thresholdsDb[i],
                kneesDb[i],
                -72.0f, // noiseGateThreshold dB
                1.0f,   // expanderRatio (disabled)
                0.0f,   // preGain dB
                if (enabled) postGainsDb[i] else 0.0f
            )
            mbc.setBand(i, band)
        }
        return mbc
    }

    private fun attachOrUpdateSessionInternal(sessionId: Int, packageName: String) {
        val existing = activeBundles[sessionId]
        if (existing != null) {
            existing.packageName = packageName
            applyParametersToBundle(existing, latestConfig)
            return
        }

        val dpResult = runCatching {
            val dpConfig = DynamicsProcessing.Config.Builder(
                DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                2, // stereo channels
                true,
                DspConstants.PRE_EQ_BAND_COUNT,
                true,
                DspConstants.MBC_BAND_COUNT,
                true,
                DspConstants.POST_EQ_BAND_COUNT,
                true
            ).setPreferredFrameDuration(10.0f).build()

            val preEq = DynamicsProcessing.Eq(true, true, DspConstants.PRE_EQ_BAND_COUNT)
            for (i in 0 until DspConstants.PRE_EQ_BAND_COUNT) {
                preEq.setBand(i, DynamicsProcessing.EqBand(true, preCutoffs[i], 0.0f))
            }

            val mbc = buildStudioMbc(latestConfig.mbcEnabled)

            val postEq = DynamicsProcessing.Eq(true, true, DspConstants.POST_EQ_BAND_COUNT)
            for (i in 0 until DspConstants.POST_EQ_BAND_COUNT) {
                postEq.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], 0.0f))
            }

            val dynamics = DynamicsProcessing(EFFECT_PRIORITY, sessionId, dpConfig)
            dynamics.enabled = true

            val virtualizer = runCatching {
                Virtualizer(EFFECT_PRIORITY - 1, sessionId)
            }.getOrNull()

            SessionDspBundle(
                sessionId = sessionId,
                packageName = packageName,
                dynamics = dynamics,
                preEq = preEq,
                mbc = mbc,
                postEq = postEq,
                virtualizer = virtualizer
            )
        }

        dpResult.onSuccess { bundle ->
            activeBundles[sessionId] = bundle
            applyParametersToBundle(bundle, latestConfig)
            _engineStatusMessage.value = if (activeBundles.containsKey(GLOBAL_SESSION_ID)) {
                "Active • Global Mix + ${activeBundles.size - 1} App Sessions"
            } else {
                "Active • ${activeBundles.size} App Sessions"
            }
        }.onFailure { err ->
            Log.w(TAG, "Unable to attach DynamicsProcessing to session $sessionId ($packageName): ${err.message}")
            if (sessionId == GLOBAL_SESSION_ID) {
                _engineStatusMessage.value = "App-Session Mode (Global Session 0 restricted by HAL)"
            }
        }
    }

    private fun applyParametersToAllBundles(config: PersistedDspConfig) {
        val (preGains, postGains) = BiquadMath.synthesizeStageGains(
            preCenters = preCenters,
            postCenters = postCenters,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent,
            stageMode = config.stageMode
        )
        val effectivePreamp = BiquadMath.effectivePreampDb(
            manualPreampDb = config.preampDb,
            autoPreamp = config.autoPreamp,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent
        )
        val mbc = buildStudioMbc(config.mbcEnabled)
        val limiter = DynamicsProcessing.Limiter(
            true,
            config.limiterEnabled,
            0, // stereo-linked
            DspConstants.LIMITER_ATTACK_MS,
            DspConstants.LIMITER_RELEASE_MS,
            DspConstants.LIMITER_RATIO,
            DspConstants.LIMITER_THRESHOLD_DBFS,
            0.0f
        )
        val virtStrength = ((config.virtualizerPercent.coerceIn(0f, 100f) / 100f) * 1000f)
            .roundToInt()
            .coerceIn(0, 1000)
            .toShort()

        val deadSessions = ArrayList<Int>()
        for ((sessionId, bundle) in activeBundles) {
            val ok = applySynthesizedToBundle(
                bundle = bundle,
                enabled = config.dspEnabled,
                effectivePreampDb = effectivePreamp,
                preGains = preGains,
                mbc = mbc,
                postGains = postGains,
                limiter = limiter,
                virtualizerStrength = virtStrength
            )
            if (!ok && sessionId != GLOBAL_SESSION_ID) {
                deadSessions.add(sessionId)
            }
        }
        for (dead in deadSessions) {
            knownAppSessions.remove(dead)
            activeBundles.remove(dead)?.releaseSafe()
        }
    }

    private fun applyParametersToBundle(bundle: SessionDspBundle, config: PersistedDspConfig) {
        val (preGains, postGains) = BiquadMath.synthesizeStageGains(
            preCenters = preCenters,
            postCenters = postCenters,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent,
            stageMode = config.stageMode
        )
        val effectivePreamp = BiquadMath.effectivePreampDb(
            manualPreampDb = config.preampDb,
            autoPreamp = config.autoPreamp,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent
        )
        val mbc = buildStudioMbc(config.mbcEnabled)
        val limiter = DynamicsProcessing.Limiter(
            true,
            config.limiterEnabled,
            0,
            DspConstants.LIMITER_ATTACK_MS,
            DspConstants.LIMITER_RELEASE_MS,
            DspConstants.LIMITER_RATIO,
            DspConstants.LIMITER_THRESHOLD_DBFS,
            0.0f
        )
        val virtStrength = ((config.virtualizerPercent.coerceIn(0f, 100f) / 100f) * 1000f)
            .roundToInt()
            .coerceIn(0, 1000)
            .toShort()

        val playbackActive = _isAudioPlayingFlow.value || runCatching { audioManager.isMusicActive }.getOrDefault(false)
        val shouldProcessNow = config.dspEnabled && (!config.ultraLowBatteryMode || playbackActive)

        applySynthesizedToBundle(
            bundle = bundle,
            enabled = shouldProcessNow,
            effectivePreampDb = effectivePreamp,
            preGains = preGains,
            mbc = mbc,
            postGains = postGains,
            limiter = limiter,
            virtualizerStrength = virtStrength
        )
    }

    private fun applySynthesizedToBundle(
        bundle: SessionDspBundle,
        enabled: Boolean,
        effectivePreampDb: Float,
        preGains: FloatArray,
        mbc: DynamicsProcessing.Mbc,
        postGains: FloatArray,
        limiter: DynamicsProcessing.Limiter,
        virtualizerStrength: Short
    ): Boolean {
        return runCatching {
            val dp = bundle.dynamics
            if (dp.enabled != enabled) {
                dp.enabled = enabled
            }
            dp.setInputGainAllChannelsTo(effectivePreampDb)

            for (i in preGains.indices) {
                bundle.preEq.setBand(i, DynamicsProcessing.EqBand(true, preCutoffs[i], preGains[i]))
            }
            dp.setPreEqAllChannelsTo(bundle.preEq)

            dp.setMbcAllChannelsTo(mbc)

            for (i in postGains.indices) {
                bundle.postEq.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], postGains[i]))
            }
            dp.setPostEqAllChannelsTo(bundle.postEq)

            dp.setLimiterAllChannelsTo(limiter)

            bundle.virtualizer?.let { virt ->
                runCatching {
                    val useVirt = enabled && virtualizerStrength > 0
                    if (virt.enabled != useVirt) {
                        virt.enabled = useVirt
                    }
                    if (useVirt && virt.strengthSupported) {
                        virt.setStrength(virtualizerStrength)
                    }
                }
            }
            true
        }.getOrElse { err ->
            Log.w(TAG, "Failed updating DSP bundle for session ${bundle.sessionId}: ${err.message}")
            false
        }
    }

    private fun publishSessionSnapshot() {
        val list = activeBundles.values
            .map { bundle ->
                ActiveSessionInfo(
                    sessionId = bundle.sessionId,
                    packageName = bundle.packageName,
                    isGlobalMix = bundle.sessionId == GLOBAL_SESSION_ID
                )
            }
            .sortedWith(compareByDescending<ActiveSessionInfo> { it.isGlobalMix }.thenBy { it.sessionId })
        _activeSessions.value = list
        val playbackActive = _isAudioPlayingFlow.value || runCatching { audioManager.isMusicActive }.getOrDefault(false)
        _engineStatusMessage.value = when {
            !latestConfig.dspEnabled -> "DSP Engine Bypassed"
            latestConfig.ultraLowBatteryMode && !playbackActive -> "Ultra-Low Battery Idle Sleep (0.0% DSP)"
            list.isEmpty() -> "Waiting for Audio Stream"
            list.any { it.isGlobalMix } -> {
                val extra = list.count { !it.isGlobalMix }
                if (extra > 0) "Global Mix (0) + $extra Player Session(s)" else "System-Wide Global Mix (Session 0)"
            }
            else -> "${list.size} Active Player Session(s)"
        }
    }
}
