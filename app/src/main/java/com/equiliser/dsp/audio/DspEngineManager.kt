@file:Suppress("DEPRECATION")

package com.equiliser.dsp.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.media.audiofx.BassBoost
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.Virtualizer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.content.ContextCompat
import com.equiliser.dsp.model.ActiveSessionInfo
import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.model.EqStageMode
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.preset.BuiltInPresets
import com.equiliser.dsp.security.RuntimeIntegrityGuard
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Low-latency system AudioFX DSP engine built on Android 9+ `DynamicsProcessing`
 * (5 ms lookahead frame buffer, 32-band Pre-EQ, 4-band MBC, 64-band per-channel Post-EQ,
 * and -0.1 dBFS lookahead limiter) with clean `Equalizer` + `LoudnessEnhancer` + `Virtualizer`
 * hardware fallback and VoIP/cellular Call Clarity routing.
 */
class DspEngineManager(context: Context) {

    companion object {
        private const val TAG = "EquiliserDspEngine"
        private const val GLOBAL_SESSION_ID = 0
        private const val EFFECT_PRIORITY = Int.MAX_VALUE
        private const val LOOKAHEAD_FRAME_MS = 5.0f
        private val MBC_CUTOFFS_HZ = floatArrayOf(120f, 600f, 4000f, 20000f)
    }

    private class SessionDspBundle(
        val sessionId: Int,
        var packageName: String,
        val dynamics: DynamicsProcessing?,
        val preEq: DynamicsProcessing.Eq?,
        val mbc: DynamicsProcessing.Mbc?,
        val postEqLeft: DynamicsProcessing.Eq?,
        val postEqRight: DynamicsProcessing.Eq?,
        val fallbackEqualizer: Equalizer?,
        val fallbackLoudness: LoudnessEnhancer?,
        val virtualizer: Virtualizer?,
        val bassBoost: BassBoost?
    ) {
        var lastPreGains: FloatArray? = null
        var lastPostGains: FloatArray? = null

        fun releaseSafe() {
            runCatching {
                dynamics?.let { dp ->
                    runCatching { dp.setInputGainAllChannelsTo(0.0f) }
                    runCatching {
                        preEq?.isEnabled = false
                        if (preEq != null) dp.setPreEqAllChannelsTo(preEq)
                    }
                    runCatching {
                        mbc?.isEnabled = false
                        if (mbc != null) dp.setMbcAllChannelsTo(mbc)
                    }
                    runCatching {
                        postEqLeft?.isEnabled = false
                        if (postEqLeft != null) dp.setPostEqAllChannelsTo(postEqLeft)
                    }
                    runCatching {
                        dp.setLimiterAllChannelsTo(
                            DynamicsProcessing.Limiter(true, false, 0, 2.0f, 60.0f, 1.0f, 0.0f, 0.0f)
                        )
                    }
                    dp.enabled = false
                    dp.release()
                }
            }
            runCatching {
                fallbackEqualizer?.let { eq ->
                    val n = eq.numberOfBands.toInt().coerceAtLeast(0)
                    for (i in 0 until n) {
                        runCatching { eq.setBandLevel(i.toShort(), 0) }
                    }
                    eq.enabled = false
                    eq.release()
                }
            }
            runCatching {
                fallbackLoudness?.let { le ->
                    le.setTargetGain(0)
                    le.enabled = false
                    le.release()
                }
            }
            runCatching {
                virtualizer?.let { virt ->
                    if (virt.strengthSupported) virt.setStrength(0)
                    virt.enabled = false
                    virt.release()
                }
            }
            runCatching {
                bassBoost?.let { bb ->
                    if (bb.strengthSupported) bb.setStrength(0)
                    bb.enabled = false
                    bb.release()
                }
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

    private val _isCallActiveFlow = MutableStateFlow(false)
    val isCallActiveFlow: StateFlow<Boolean> = _isCallActiveFlow.asStateFlow()

    private val _stereoVolumesFlow = MutableStateFlow(1.0f to 1.0f)
    val stereoVolumesFlow: StateFlow<Pair<Float, Float>> = _stereoVolumesFlow.asStateFlow()

    @Volatile
    private var adaptiveBandOffsetsDb: FloatArray = FloatArray(10)

    private val _adaptiveBandOffsetsFlow = MutableStateFlow(FloatArray(10))
    val adaptiveBandOffsetsFlow: StateFlow<FloatArray> = _adaptiveBandOffsetsFlow.asStateFlow()

    private val _adaptiveModeLabelFlow = MutableStateFlow("Studio Reference Baseline")
    val adaptiveModeLabelFlow: StateFlow<String> = _adaptiveModeLabelFlow.asStateFlow()

    private var orbitJob: Job? = null
    private var orbitPhaseRad: Double = 0.0
    private var lastOrbitTickMs: Long = 0L

    private var playbackCallbackRegistered = false
    private var modeListenerRegistered = false

    private val delayedPlaybackCheckRunnable = Runnable {
        if (!sessionSuspended) {
            updatePlaybackState(null)
        }
    }

    private val playbackCallback = object : AudioManager.AudioPlaybackCallback() {
        override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>?) {
            if (sessionSuspended) return
            updatePlaybackState(configs)
            mainHandler.removeCallbacks(delayedPlaybackCheckRunnable)
            mainHandler.postDelayed(delayedPlaybackCheckRunnable, 160L)
        }
    }

    private val modeChangedListener: Any? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        AudioManager.OnModeChangedListener {
            if (!sessionSuspended) {
                updatePlaybackState(null)
            }
        }
    } else {
        null
    }

    private fun detectVoiceCallActive(configs: List<AudioPlaybackConfiguration>?): Boolean {
        val mode = runCatching { audioManager.mode }.getOrDefault(AudioManager.MODE_NORMAL)
        if (mode == AudioManager.MODE_IN_COMMUNICATION || mode == AudioManager.MODE_IN_CALL) {
            return true
        }
        val activeConfigs = configs ?: runCatching { audioManager.activePlaybackConfigurations }.getOrNull()
        return activeConfigs?.any { cfg ->
            val usage = cfg.audioAttributes.usage
            usage == AudioAttributes.USAGE_VOICE_COMMUNICATION ||
                usage == AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING
        } == true
    }

    private fun updatePlaybackState(configs: List<AudioPlaybackConfiguration>?) {
        val musicActive = runCatching { audioManager.isMusicActive }.getOrDefault(false)
        val inCallNow = detectVoiceCallActive(configs)
        val activeNow = musicActive || (inCallNow && latestConfig.callClarityEnabled)

        val callChanged = _isCallActiveFlow.value != inCallNow
        val activeChanged = _isAudioPlayingFlow.value != activeNow
        if (callChanged) {
            _isCallActiveFlow.value = inCallNow
        }
        if (activeChanged) {
            _isAudioPlayingFlow.value = activeNow
        }
        if (!callChanged && !activeChanged && activeBundles.isNotEmpty()) {
            return
        }

        dspScope.launch {
            if (!sessionSuspended) {
                reconcileSessionsInternal()
                if (latestConfig.dspEnabled) {
                    applyParametersToAllBundles(latestConfig)
                }
                reconcileOrbitLoop()
                publishSessionSnapshot()
            }
        }
    }

    fun startCallbacks() {
        if (!playbackCallbackRegistered) {
            playbackCallbackRegistered = true
            audioManager.registerAudioPlaybackCallback(playbackCallback, mainHandler)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !modeListenerRegistered) {
            val listener = modeChangedListener as? AudioManager.OnModeChangedListener
            if (listener != null) {
                runCatching {
                    audioManager.addOnModeChangedListener(
                        ContextCompat.getMainExecutor(appContext),
                        listener
                    )
                    modeListenerRegistered = true
                }
            }
        }
        val inCallNow = detectVoiceCallActive(null)
        _isCallActiveFlow.value = inCallNow
        _isAudioPlayingFlow.value = runCatching { audioManager.isMusicActive }.getOrDefault(false) ||
            (inCallNow && latestConfig.callClarityEnabled)
    }

    fun resumeSession(config: PersistedDspConfig) {
        latestConfig = config
        sessionSuspended = false
        startCallbacks()
        applyConfig(config)
    }

    fun stopAndReleaseAllImmediate() {
        sessionSuspended = true
        orbitJob?.cancel()
        orbitJob = null
        _stereoVolumesFlow.value = 1.0f to 1.0f
        mainHandler.removeCallbacksAndMessages(null)
        _isAudioPlayingFlow.value = false
        _isCallActiveFlow.value = false
        if (playbackCallbackRegistered) {
            playbackCallbackRegistered = false
            runCatching { audioManager.unregisterAudioPlaybackCallback(playbackCallback) }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && modeListenerRegistered) {
            val listener = modeChangedListener as? AudioManager.OnModeChangedListener
            if (listener != null) {
                runCatching { audioManager.removeOnModeChangedListener(listener) }
            }
            modeListenerRegistered = false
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

    fun bypassAndReleaseAllImmediate() {
        latestConfig = latestConfig.copy(dspEnabled = false)
        orbitJob?.cancel()
        orbitJob = null
        _stereoVolumesFlow.value = 1.0f to 1.0f
        val snapshot = activeBundles.values.toList()
        activeBundles.clear()
        snapshot.forEach { it.releaseSafe() }
        _activeSessions.value = emptyList()
        _engineStatusMessage.value = "DSP Engine Bypassed"
        dspScope.launch {
            activeBundles.values.forEach { it.releaseSafe() }
            activeBundles.clear()
            publishSessionSnapshot()
        }
    }

    fun preferredVisualizerSessionId(): Int {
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
        if (!config.autoGenrePresetMode) {
            adaptiveBandOffsetsDb = FloatArray(10)
            _adaptiveBandOffsetsFlow.value = FloatArray(10)
            _adaptiveModeLabelFlow.value = "Studio Reference Baseline"
        }
        if (!config.dspEnabled) {
            bypassAndReleaseAllImmediate()
            return
        }
        if (sessionSuspended) return
        dspScope.launch {
            if (sessionSuspended) return@launch
            reconcileSessionsInternal()
            if (latestConfig.dspEnabled) {
                applyParametersToAllBundles(latestConfig)
            }
            reconcileOrbitLoop()
            publishSessionSnapshot()
        }
    }

    fun applyAdaptiveBandOffsets(offsetsDb: FloatArray, modeLabel: String, commitToDsp: Boolean) {
        val copy = if (offsetsDb.size >= 10) offsetsDb.copyOf(10) else FloatArray(10)
        adaptiveBandOffsetsDb = copy
        _adaptiveBandOffsetsFlow.value = copy
        if (_adaptiveModeLabelFlow.value != modeLabel) {
            _adaptiveModeLabelFlow.value = modeLabel
        }
        if (!commitToDsp || sessionSuspended) return
        val cfg = latestConfig
        if (!cfg.dspEnabled || !cfg.autoGenrePresetMode) return
        dspScope.launch {
            if (!sessionSuspended && latestConfig.dspEnabled && latestConfig.autoGenrePresetMode) {
                applyParametersToAllBundles(latestConfig)
            }
        }
    }

    fun clearAdaptiveBandOffsets() {
        val zeros = FloatArray(10)
        adaptiveBandOffsetsDb = zeros
        _adaptiveBandOffsetsFlow.value = zeros
        _adaptiveModeLabelFlow.value = "Studio Reference Baseline"
    }

    private fun computeChannelSpatialOffsets(
        config: PersistedDspConfig,
        phaseRad: Double,
        isCallVoice: Boolean
    ): Triple<Float, Float, Float> {
        if (!config.dspEnabled || isCallVoice) {
            _stereoVolumesFlow.value = 1.0f to 1.0f
            return Triple(0f, 0f, 0f)
        }
        val bal = (config.stereoBalance.coerceIn(-100f, 100f)) / 100f
        val orbitPan = if (config.orbit3dEnabled) {
            (sin(phaseRad).toFloat()) * (config.orbit3dDepthPercent.coerceIn(15f, 100f) / 100f)
        } else {
            0f
        }
        val pan = (orbitPan + bal).coerceIn(-1f, 1f)
        if (abs(pan) < 0.01f && !config.orbit3dEnabled) {
            _stereoVolumesFlow.value = 1.0f to 1.0f
            return Triple(0f, 0f, 0f)
        }

        val leftDb = if (pan > 0f) (-16.5f * pan) else (-1.8f * pan)
        val rightDb = if (pan < 0f) (16.5f * pan) else (1.8f * pan)

        val leftLin = min(1.0f, max(0.08f, if (pan > 0f) 1.0f - 0.88f * pan else 1.0f))
        val rightLin = min(1.0f, max(0.08f, if (pan < 0f) 1.0f + 0.88f * pan else 1.0f))
        _stereoVolumesFlow.value = leftLin to rightLin
        return Triple(leftDb, rightDb, pan)
    }

    private fun applySpatialPostEqChannels(
        dp: DynamicsProcessing,
        postEqLeft: DynamicsProcessing.Eq,
        postEqRight: DynamicsProcessing.Eq,
        basePostGains: FloatArray,
        config: PersistedDspConfig,
        pan: Float,
        frontBack: Float,
        isCallVoice: Boolean
    ) {
        val binauralActive = config.binaural3dEnabled && !isCallVoice
        val orbitActive = config.orbit3dEnabled && !isCallVoice

        if (!binauralActive && !orbitActive && abs(pan) < 0.02f) {
            for (i in basePostGains.indices) {
                postEqLeft.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], basePostGains[i]))
            }
            dp.setPostEqAllChannelsTo(postEqLeft)
            return
        }

        val surroundNorm = if (binauralActive) {
            (config.binauralSurroundIntensityPercent.coerceIn(0f, 100f) / 100f)
        } else 0f
        val roomNorm = if (binauralActive) {
            (config.binauralRoomSizePercent.coerceIn(0f, 100f) / 100f)
        } else 0f

        for (i in basePostGains.indices) {
            val fc = postCenters[i]
            val hrtfWeight = if (fc >= 1600f) min(1f, (fc - 1600f) / 4400f) else 0f
            val elevDb = if (orbitActive) frontBack * 1.4f * hrtfWeight else 0f
            val orbitLeft = (if (pan > 0f) -5.5f * pan else -1.8f * pan) * hrtfWeight + elevDb
            val orbitRight = (if (pan < 0f) 5.5f * pan else 1.8f * pan) * hrtfWeight + elevDb

            // Binaural room early-reflection warmth + subtle L/R pinna spectral decorrelation
            var binauralLeft = 0f
            var binauralRight = 0f
            if (binauralActive) {
                val roomWarmth = if (fc in 140f..520f) roomNorm * 1.35f else 0f
                val pinnaAir = if (fc >= 2400f) surroundNorm * 1.65f * min(1f, (fc - 2400f) / 5600f) else 0f
                val combPhase = sin((i.toDouble() * (0.55 + roomNorm * 0.35))).toFloat()
                val decorrelationDb = combPhase * surroundNorm * 1.15f * (if (fc >= 320f) 1f else 0.25f)
                binauralLeft = roomWarmth + pinnaAir + decorrelationDb
                binauralRight = roomWarmth + pinnaAir - decorrelationDb
            }

            val leftGain = (basePostGains[i] + orbitLeft + binauralLeft).coerceIn(-24f, 24f)
            val rightGain = (basePostGains[i] + orbitRight + binauralRight).coerceIn(-24f, 24f)
            postEqLeft.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], leftGain))
            postEqRight.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], rightGain))
        }
        dp.setPostEqByChannelIndex(0, postEqLeft)
        dp.setPostEqByChannelIndex(1, postEqRight)
    }

    private fun reconcileOrbitLoop() {
        val cfg = latestConfig
        val isCall = _isCallActiveFlow.value && cfg.callClarityEnabled
        val playbackActive = _isAudioPlayingFlow.value ||
            knownAppSessions.isNotEmpty() ||
            runCatching { audioManager.isMusicActive }.getOrDefault(false)

        val shouldSpin = !sessionSuspended && cfg.dspEnabled && cfg.orbit3dEnabled && !isCall &&
            (!cfg.ultraLowBatteryMode || playbackActive)

        if (!shouldSpin) {
            orbitJob?.cancel()
            orbitJob = null
            computeChannelSpatialOffsets(cfg, orbitPhaseRad, isCall)
            return
        }
        if (orbitJob?.isActive == true) return

        lastOrbitTickMs = android.os.SystemClock.elapsedRealtime()
        orbitJob = dspScope.launch {
            while (isActive && !sessionSuspended) {
                val curCfg = latestConfig
                val callNow = _isCallActiveFlow.value && curCfg.callClarityEnabled
                val activeNow = _isAudioPlayingFlow.value || knownAppSessions.isNotEmpty()
                if (!curCfg.dspEnabled || !curCfg.orbit3dEnabled || callNow || (curCfg.ultraLowBatteryMode && !activeNow)) {
                    computeChannelSpatialOffsets(curCfg, orbitPhaseRad, callNow)
                    break
                }
                val now = android.os.SystemClock.elapsedRealtime()
                val dtSec = ((now - lastOrbitTickMs).coerceIn(10L, 120L)) / 1000.0
                lastOrbitTickMs = now
                val speedHz = curCfg.orbit3dSpeedHz.coerceIn(0.05f, 0.50f).toDouble()
                orbitPhaseRad = (orbitPhaseRad + 2.0 * PI * speedHz * dtSec) % (2.0 * PI)

                val runtimeCfg = resolveEffectiveRuntimeConfig(curCfg)
                val effPreamp = BiquadMath.effectivePreampDb(
                    manualPreampDb = runtimeCfg.preampDb,
                    autoPreamp = runtimeCfg.autoPreamp,
                    bands = runtimeCfg.bands,
                    bassBoostPercent = runtimeCfg.bassBoostPercent,
                    autoEqProfileId = runtimeCfg.autoEqProfileId,
                    subBassPunchPercent = runtimeCfg.subBassPunchPercent,
                    fidelityEnhancerPercent = runtimeCfg.fidelityEnhancerPercent,
                    nightModeEnabled = runtimeCfg.nightModeEnabled
                )
                val (leftOffDb, rightOffDb, pan) = computeChannelSpatialOffsets(runtimeCfg, orbitPhaseRad, false)
                val frontBack = cos(orbitPhaseRad).toFloat()
                val (_, basePostGains) = BiquadMath.synthesizeStageGains(
                    preCenters = preCenters,
                    postCenters = postCenters,
                    bands = runtimeCfg.bands,
                    bassBoostPercent = runtimeCfg.bassBoostPercent,
                    stageMode = runtimeCfg.stageMode,
                    autoEqProfileId = runtimeCfg.autoEqProfileId,
                    subBassPunchPercent = runtimeCfg.subBassPunchPercent,
                    fidelityEnhancerPercent = runtimeCfg.fidelityEnhancerPercent,
                    nightModeEnabled = runtimeCfg.nightModeEnabled
                )

                for (bundle in activeBundles.values) {
                    val dp = bundle.dynamics ?: continue
                    val postEqL = bundle.postEqLeft ?: continue
                    val postEqR = bundle.postEqRight ?: continue
                    runCatching {
                        dp.setInputGainbyChannel(0, effPreamp + leftOffDb)
                        dp.setInputGainbyChannel(1, effPreamp + rightOffDb)
                        applySpatialPostEqChannels(
                            dp = dp,
                            postEqLeft = postEqL,
                            postEqRight = postEqR,
                            basePostGains = basePostGains,
                            config = runtimeCfg,
                            pan = pan,
                            frontBack = frontBack,
                            isCallVoice = false
                        )
                    }
                }
                delay(40L)
            }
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

        val attachGlobal = cfg.attachGlobalMix || (_isCallActiveFlow.value && cfg.callClarityEnabled)
        if (attachGlobal) {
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

    private fun resolveEffectiveRuntimeConfig(base: PersistedDspConfig): PersistedDspConfig {
        val integrity = RuntimeIntegrityGuard.verify(appContext)
        if (integrity.isCompromised) {
            return base.copy(
                dspEnabled = false,
                bands = PersistedDspConfig.defaultFlatBands(),
                preampDb = 0f,
                bassBoostPercent = 0f,
                virtualizerPercent = 0f,
                binaural3dEnabled = false,
                subBassPunchPercent = 0f,
                fidelityEnhancerPercent = 0f,
                nightModeEnabled = false,
                autoEqProfileId = null
            )
        }

        val inCallClarity = base.callClarityEnabled && _isCallActiveFlow.value
        if (inCallClarity) {
            val callPreset = BuiltInPresets.findById(BuiltInPresets.CALL_VOICE_PRESET_ID)
            if (callPreset != null) {
                return base.copy(
                    bands = callPreset.bands,
                    preampDb = callPreset.preampDb,
                    autoPreamp = true,
                    bassBoostPercent = 0f,
                    virtualizerPercent = 0f,
                    binaural3dEnabled = false,
                    subBassPunchPercent = 0f,
                    fidelityEnhancerPercent = 0f,
                    nightModeEnabled = false,
                    mbcEnabled = true,
                    limiterEnabled = true,
                    stageMode = EqStageMode.PRE_EQ_ONLY
                )
            }
        }

        return base
    }

    private fun buildStudioMbc(config: PersistedDspConfig, isCallVoice: Boolean): DynamicsProcessing.Mbc {
        val punchNorm = (config.subBassPunchPercent.coerceIn(0f, 100f) / 100f)
        val fidelityNorm = (config.fidelityEnhancerPercent.coerceIn(0f, 100f) / 100f)
        val nightActive = config.nightModeEnabled && !isCallVoice
        val mbcActive = config.mbcEnabled || nightActive || punchNorm > 0.01f || fidelityNorm > 0.01f

        val mbc = DynamicsProcessing.Mbc(true, mbcActive, DspConstants.MBC_BAND_COUNT)
        val attacksMs = when {
            nightActive -> floatArrayOf(5.0f, 7.0f, 6.0f, 4.0f)
            else -> floatArrayOf(8.0f - punchNorm * 2.5f, 12.0f, 10.0f, 6.0f)
        }
        val releasesMs = when {
            nightActive -> floatArrayOf(120.0f, 140.0f, 125.0f, 95.0f)
            else -> floatArrayOf(95.0f - punchNorm * 20.0f, 110.0f, 90.0f, 75.0f)
        }
        val ratios = when {
            isCallVoice -> floatArrayOf(2.4f, 1.85f, 1.75f, 2.0f)
            nightActive -> floatArrayOf(4.2f, 3.8f, 4.0f, 3.6f)
            else -> floatArrayOf(1.25f + punchNorm * 0.35f, 1.18f, 1.18f, 1.22f + fidelityNorm * 0.22f)
        }
        val thresholdsDb = when {
            isCallVoice -> floatArrayOf(-18.0f, -16.5f, -16.0f, -17.0f)
            nightActive -> floatArrayOf(-24.0f, -24.0f, -24.0f, -23.0f)
            else -> floatArrayOf(-8.5f - punchNorm * 2.0f, -9.5f, -9.5f, -8.5f - fidelityNorm * 1.5f)
        }
        val kneesDb = if (nightActive) {
            floatArrayOf(9.0f, 9.5f, 9.5f, 9.0f)
        } else {
            floatArrayOf(6.0f, 7.0f, 7.0f, 6.0f)
        }
        val postGainsDb = when {
            isCallVoice -> floatArrayOf(-1.5f, 1.2f, 1.8f, 0.2f)
            nightActive -> floatArrayOf(
                2.2f + punchNorm * 1.4f,
                5.4f,
                5.8f,
                2.8f + fidelityNorm * 1.5f
            )
            else -> floatArrayOf(
                0.6f + punchNorm * 2.6f,
                0.2f,
                0.3f,
                0.3f + fidelityNorm * 2.1f
            )
        }

        for (i in 0 until DspConstants.MBC_BAND_COUNT) {
            val band = DynamicsProcessing.MbcBand(
                mbcActive,
                MBC_CUTOFFS_HZ[i],
                attacksMs[i],
                releasesMs[i],
                ratios[i],
                thresholdsDb[i],
                kneesDb[i],
                -72.0f,
                1.0f,
                0.0f,
                if (mbcActive) postGainsDb[i] else 0.0f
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
                2,
                true,
                DspConstants.PRE_EQ_BAND_COUNT,
                true,
                DspConstants.MBC_BAND_COUNT,
                true,
                DspConstants.POST_EQ_BAND_COUNT,
                true
            )
                .setPreferredFrameDuration(10.0f)
                .build()

            val preEq = DynamicsProcessing.Eq(true, true, DspConstants.PRE_EQ_BAND_COUNT)
            for (i in 0 until DspConstants.PRE_EQ_BAND_COUNT) {
                preEq.setBand(i, DynamicsProcessing.EqBand(true, preCutoffs[i], 0.0f))
            }

            val mbc = buildStudioMbc(latestConfig, _isCallActiveFlow.value && latestConfig.callClarityEnabled)

            val postEqLeft = DynamicsProcessing.Eq(true, true, DspConstants.POST_EQ_BAND_COUNT)
            val postEqRight = DynamicsProcessing.Eq(true, true, DspConstants.POST_EQ_BAND_COUNT)
            for (i in 0 until DspConstants.POST_EQ_BAND_COUNT) {
                postEqLeft.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], 0.0f))
                postEqRight.setBand(i, DynamicsProcessing.EqBand(true, postCutoffs[i], 0.0f))
            }

            val dynamics = DynamicsProcessing(EFFECT_PRIORITY, sessionId, dpConfig)
            dynamics.enabled = true

            val virtualizer = runCatching { Virtualizer(EFFECT_PRIORITY - 1, sessionId) }.getOrNull()
            val bassBoost = runCatching { BassBoost(EFFECT_PRIORITY - 2, sessionId) }.getOrNull()

            SessionDspBundle(
                sessionId = sessionId,
                packageName = packageName,
                dynamics = dynamics,
                preEq = preEq,
                mbc = mbc,
                postEqLeft = postEqLeft,
                postEqRight = postEqRight,
                fallbackEqualizer = null,
                fallbackLoudness = null,
                virtualizer = virtualizer,
                bassBoost = bassBoost
            )
        }

        dpResult.onSuccess { bundle ->
            activeBundles[sessionId] = bundle
            applyParametersToBundle(bundle, latestConfig)
        }.onFailure { err ->
            Log.w(TAG, "DynamicsProcessing unavailable on session $sessionId ($packageName): ${err.message}")
            val fallbackBundle = createFallbackBundle(sessionId, packageName)
            if (fallbackBundle != null) {
                activeBundles[sessionId] = fallbackBundle
                applyParametersToBundle(fallbackBundle, latestConfig)
            } else if (sessionId == GLOBAL_SESSION_ID) {
                _engineStatusMessage.value = "App-Session Mode (Global Session 0 restricted by HAL)"
            }
        }
    }

    private fun createFallbackBundle(sessionId: Int, packageName: String): SessionDspBundle? {
        return runCatching {
            val eq = Equalizer(EFFECT_PRIORITY, sessionId).apply { enabled = true }
            val loudness = runCatching {
                LoudnessEnhancer(sessionId).apply { enabled = false }
            }.getOrNull()
            val virt = runCatching { Virtualizer(EFFECT_PRIORITY - 1, sessionId) }.getOrNull()
            val bb = runCatching { BassBoost(EFFECT_PRIORITY - 2, sessionId) }.getOrNull()
            SessionDspBundle(
                sessionId = sessionId,
                packageName = packageName,
                dynamics = null,
                preEq = null,
                mbc = null,
                postEqLeft = null,
                postEqRight = null,
                fallbackEqualizer = eq,
                fallbackLoudness = loudness,
                virtualizer = virt,
                bassBoost = bb
            )
        }.getOrNull()
    }

    private fun applyParametersToAllBundles(config: PersistedDspConfig) {
        val deadSessions = ArrayList<Int>()
        for ((sessionId, bundle) in activeBundles) {
            val ok = applyParametersToBundle(bundle, config)
            if (!ok && sessionId != GLOBAL_SESSION_ID) {
                deadSessions.add(sessionId)
            }
        }
        for (dead in deadSessions) {
            knownAppSessions.remove(dead)
            activeBundles.remove(dead)?.releaseSafe()
        }
    }

    private fun applyParametersToBundle(bundle: SessionDspBundle, rawConfig: PersistedDspConfig): Boolean {
        val isCallVoice = rawConfig.callClarityEnabled && _isCallActiveFlow.value
        val config = resolveEffectiveRuntimeConfig(rawConfig)

        val (preGains, postGains) = BiquadMath.synthesizeStageGains(
            preCenters = preCenters,
            postCenters = postCenters,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent,
            stageMode = config.stageMode,
            autoEqProfileId = config.autoEqProfileId,
            subBassPunchPercent = config.subBassPunchPercent,
            fidelityEnhancerPercent = config.fidelityEnhancerPercent,
            nightModeEnabled = config.nightModeEnabled
        )
        val effectivePreamp = BiquadMath.effectivePreampDb(
            manualPreampDb = config.preampDb,
            autoPreamp = config.autoPreamp,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent,
            autoEqProfileId = config.autoEqProfileId,
            subBassPunchPercent = config.subBassPunchPercent,
            fidelityEnhancerPercent = config.fidelityEnhancerPercent,
            nightModeEnabled = config.nightModeEnabled
        )
        val mbc = buildStudioMbc(config, isCallVoice)
        val limiter = DynamicsProcessing.Limiter(
            true,
            config.limiterEnabled,
            0,
            2.0f,
            60.0f,
            6.0f,
            if (isCallVoice) -0.5f else -0.3f,
            0.0f
        )
        val baseVirt = ((config.virtualizerPercent.coerceIn(0f, 100f) / 100f) * 1000f)
            .roundToInt()
            .coerceIn(0, 1000)
        val binauralVirt = if (config.binaural3dEnabled && !isCallVoice) {
            val intensity = config.binauralSurroundIntensityPercent.coerceIn(0f, 100f) / 100f
            val room = config.binauralRoomSizePercent.coerceIn(0f, 100f) / 100f
            ((intensity * 0.78f + room * 0.22f) * 1000f).roundToInt().coerceIn(200, 1000)
        } else {
            0
        }
        val orbitVirt = if (config.orbit3dEnabled && !isCallVoice) 780 else 0
        val virtStrength = max(baseVirt, max(binauralVirt, orbitVirt)).toShort()
        val bassStrength = if (isCallVoice) {
            0.toShort()
        } else {
            ((config.bassBoostPercent.coerceIn(0f, 100f) * 5.8f) +
                (config.subBassPunchPercent.coerceIn(0f, 100f) * 4.2f))
                .roundToInt()
                .coerceIn(0, 1000)
                .toShort()
        }

        // Keep attached AudioEffects enabled whenever dspEnabled is true so AudioFlinger never
        // flushes overlap-add buffers mid-stream or drops EQ while switching apps.
        val shouldProcessNow = config.dspEnabled

        return applySynthesizedToBundle(
            bundle = bundle,
            runtimeConfig = config,
            enabled = shouldProcessNow,
            effectivePreampDb = effectivePreamp,
            preGains = preGains,
            mbc = mbc,
            postGains = postGains,
            limiter = limiter,
            virtualizerStrength = virtStrength,
            bassBoostStrength = bassStrength,
            isCallVoice = isCallVoice
        )
    }

    private fun applySynthesizedToBundle(
        bundle: SessionDspBundle,
        runtimeConfig: PersistedDspConfig,
        enabled: Boolean,
        effectivePreampDb: Float,
        preGains: FloatArray,
        mbc: DynamicsProcessing.Mbc,
        postGains: FloatArray,
        limiter: DynamicsProcessing.Limiter,
        virtualizerStrength: Short,
        bassBoostStrength: Short,
        isCallVoice: Boolean
    ): Boolean {
        return runCatching {
            val dp = bundle.dynamics
            if (dp != null && bundle.preEq != null && bundle.postEqLeft != null && bundle.postEqRight != null) {
                bundle.preEq.isEnabled = enabled
                bundle.postEqLeft.isEnabled = enabled
                bundle.postEqRight.isEnabled = enabled
                if (dp.enabled != enabled) {
                    dp.enabled = enabled
                }
                val (leftOffDb, rightOffDb, pan) = computeChannelSpatialOffsets(runtimeConfig, orbitPhaseRad, isCallVoice)
                dp.setInputGainbyChannel(0, effectivePreampDb + leftOffDb)
                dp.setInputGainbyChannel(1, effectivePreampDb + rightOffDb)

                // Smooth 2-step micro-interpolation on large preset jumps to prevent HAL zipper buzz
                val prevPre = bundle.lastPreGains
                val prevPost = bundle.lastPostGains
                var maxDelta = 0f
                if (prevPre != null && prevPre.size == preGains.size) {
                    for (i in preGains.indices) {
                        maxDelta = max(maxDelta, abs(preGains[i] - prevPre[i]))
                    }
                }
                if (prevPost != null && prevPost.size == postGains.size) {
                    for (i in postGains.indices) {
                        maxDelta = max(maxDelta, abs(postGains[i] - prevPost[i]))
                    }
                }
                if (maxDelta > 3.5f && prevPre != null && prevPost != null) {
                    for (i in preGains.indices) {
                        val mid = 0.5f * (prevPre[i] + preGains[i])
                        bundle.preEq.setBand(i, DynamicsProcessing.EqBand(true, preCutoffs[i], mid))
                    }
                    dp.setPreEqAllChannelsTo(bundle.preEq)
                    val midPost = FloatArray(postGains.size) { i -> 0.5f * (prevPost[i] + postGains[i]) }
                    applySpatialPostEqChannels(
                        dp = dp,
                        postEqLeft = bundle.postEqLeft,
                        postEqRight = bundle.postEqRight,
                        basePostGains = midPost,
                        config = runtimeConfig,
                        pan = pan,
                        frontBack = cos(orbitPhaseRad).toFloat(),
                        isCallVoice = isCallVoice
                    )
                }

                for (i in preGains.indices) {
                    bundle.preEq.setBand(i, DynamicsProcessing.EqBand(true, preCutoffs[i], preGains[i]))
                }
                dp.setPreEqAllChannelsTo(bundle.preEq)
                dp.setMbcAllChannelsTo(mbc)

                applySpatialPostEqChannels(
                    dp = dp,
                    postEqLeft = bundle.postEqLeft,
                    postEqRight = bundle.postEqRight,
                    basePostGains = postGains,
                    config = runtimeConfig,
                    pan = pan,
                    frontBack = cos(orbitPhaseRad).toFloat(),
                    isCallVoice = isCallVoice
                )
                dp.setLimiterAllChannelsTo(limiter)
                bundle.lastPreGains = preGains.copyOf()
                bundle.lastPostGains = postGains.copyOf()
            } else if (bundle.fallbackEqualizer != null) {
                val eq = bundle.fallbackEqualizer
                if (eq.enabled != enabled) {
                    eq.enabled = enabled
                }
                val bandCount = eq.numberOfBands.toInt().coerceAtLeast(0)
                val range = eq.bandLevelRange
                val minMb = range.getOrElse(0) { -1500 }.toInt()
                val maxMb = range.getOrElse(1) { 1500 }.toInt()
                val centerFreqs = FloatArray(bandCount) { idx ->
                    (eq.getCenterFreq(idx.toShort()) / 1000f).coerceIn(20f, 20000f)
                }
                val sampledDb = BiquadMath.evaluateCompositeResponse(
                    sampleFrequencies = centerFreqs,
                    bands = runtimeConfig.bands,
                    bassBoostPercent = runtimeConfig.bassBoostPercent,
                    autoEqProfileId = runtimeConfig.autoEqProfileId,
                    subBassPunchPercent = runtimeConfig.subBassPunchPercent,
                    fidelityEnhancerPercent = runtimeConfig.fidelityEnhancerPercent,
                    nightModeEnabled = runtimeConfig.nightModeEnabled
                )
                for (idx in 0 until bandCount) {
                    val mb = (sampledDb[idx] * 100f).roundToInt().coerceIn(minMb, maxMb).toShort()
                    eq.setBandLevel(idx.toShort(), mb)
                }
                bundle.fallbackLoudness?.let { le ->
                    runCatching {
                        val nightMb = if (runtimeConfig.nightModeEnabled && !isCallVoice) 450 else 0
                        val punchMb = ((runtimeConfig.subBassPunchPercent.coerceIn(0f, 100f) / 100f) * 220f).roundToInt()
                        val preampMb = if (effectivePreampDb > 0f) (effectivePreampDb * 100f).roundToInt() else 0
                        val boostMb = when {
                            !enabled -> 0
                            isCallVoice -> 350
                            else -> max(nightMb, preampMb + punchMb).coerceIn(0, 750)
                        }
                        le.enabled = boostMb > 0
                        if (boostMb > 0) le.setTargetGain(boostMb)
                    }
                }
            }

            bundle.virtualizer?.let { virt ->
                runCatching {
                    val useVirt = enabled && virtualizerStrength > 0
                    if (virt.enabled != useVirt) {
                        virt.enabled = useVirt
                    }
                    if (useVirt) {
                        if (runtimeConfig.binaural3dEnabled && !isCallVoice) {
                            runCatching {
                                virt.forceVirtualizationMode(Virtualizer.VIRTUALIZATION_MODE_BINAURAL)
                            }
                        } else {
                            runCatching {
                                virt.forceVirtualizationMode(Virtualizer.VIRTUALIZATION_MODE_AUTO)
                            }
                        }
                        if (virt.strengthSupported) {
                            virt.setStrength(virtualizerStrength)
                        }
                    }
                }
            }

            bundle.bassBoost?.let { bb ->
                runCatching {
                    val useBass = enabled && bassBoostStrength > 0
                    if (bb.enabled != useBass) {
                        bb.enabled = useBass
                    }
                    if (useBass && bb.strengthSupported) {
                        bb.setStrength(bassBoostStrength)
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

        val inCallClarity = _isCallActiveFlow.value && latestConfig.callClarityEnabled
        val playbackActive = _isAudioPlayingFlow.value || inCallClarity ||
            runCatching { audioManager.isMusicActive }.getOrDefault(false)
        _engineStatusMessage.value = when {
            RuntimeIntegrityGuard.verify(appContext).isCompromised -> "Integrity Verification Failed"
            !latestConfig.dspEnabled -> "DSP Engine Bypassed"
            inCallClarity -> "Call Clarity & Voice Boost Active"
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
