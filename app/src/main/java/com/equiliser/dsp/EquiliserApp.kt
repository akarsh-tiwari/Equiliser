package com.equiliser.dsp

import android.app.Application
import android.os.Process
import android.os.SystemClock
import com.equiliser.dsp.audio.AudioDeviceMonitor
import com.equiliser.dsp.audio.AudioVisualizerEngine
import com.equiliser.dsp.audio.AutoAdaptiveEqController
import com.equiliser.dsp.audio.DspEngineManager
import com.equiliser.dsp.audio.SmartAutoPresetClassifier
import com.equiliser.dsp.audio.UiSoundAndPreviewController
import com.equiliser.dsp.data.EquiliserRepository
import com.equiliser.dsp.security.IntegrityReport
import com.equiliser.dsp.security.RuntimeIntegrityGuard
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlin.system.exitProcess

class EquiliserApp : Application() {

    private val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    lateinit var repository: EquiliserRepository
        private set

    lateinit var dspEngine: DspEngineManager
        private set

    lateinit var visualizerEngine: AudioVisualizerEngine
        private set

    lateinit var deviceMonitor: AudioDeviceMonitor
        private set

    lateinit var uiSoundController: UiSoundAndPreviewController
        private set

    val autoPresetClassifier = SmartAutoPresetClassifier()
    val autoAdaptiveController = AutoAdaptiveEqController()

    lateinit var integrityReport: IntegrityReport
        private set

    @Volatile
    var isSessionActive: Boolean = false
        private set

    override fun onCreate() {
        super.onCreate()
        integrityReport = RuntimeIntegrityGuard.verify(this)
        if (!BuildConfig.DEBUG && integrityReport.isCompromised) {
            Process.killProcess(Process.myPid())
            exitProcess(0)
        }

        repository = EquiliserRepository(this)
        dspEngine = DspEngineManager(this)
        visualizerEngine = AudioVisualizerEngine(this, dspEngine)
        uiSoundController = UiSoundAndPreviewController(this)
        deviceMonitor = AudioDeviceMonitor(this) { previousOutput, newOutput ->
            if (isSessionActive) {
                appScope.launch {
                    if (repository.configFlow.value.autoGenrePresetMode) {
                        autoPresetClassifier.reset()
                    } else {
                        repository.onOutputDeviceChanged(previousOutput, newOutput)
                    }
                }
            }
        }

        val initialCfg = repository.configFlow.value
        if (initialCfg.permanentBackgroundMode && initialCfg.dspEnabled) {
            ensureSessionActive()
        }

        appScope.launch {
            repository.configFlow.collect { cfg ->
                if (!cfg.autoGenrePresetMode) {
                    autoPresetClassifier.reset()
                }
                if (!cfg.dspEnabled) {
                    uiSoundController.stopPreview(dspEngine)
                    dspEngine.bypassAndReleaseAllImmediate()
                    visualizerEngine.onConfigChanged(cfg)
                    return@collect
                }
                if (cfg.permanentBackgroundMode && !isSessionActive) {
                    ensureSessionActive()
                }
                if (isSessionActive) {
                    dspEngine.applyConfig(cfg)
                    visualizerEngine.onConfigChanged(cfg)
                }
            }
        }

        appScope.launch {
            dspEngine.isAudioPlayingFlow.collect { playing ->
                val cfg = repository.configFlow.value
                if (isSessionActive && cfg.dspEnabled && cfg.autoGenrePresetMode && !playing) {
                    autoPresetClassifier.reset()
                }
            }
        }

        appScope.launch {
            dspEngine.stereoVolumesFlow.collect { (leftVol, rightVol) ->
                uiSoundController.applyStereoVolumes(leftVol, rightVol)
            }
        }

        appScope.launch {
            visualizerEngine.frameFlow.collect { frame ->
                val cfg = repository.configFlow.value
                if (isSessionActive &&
                    cfg.dspEnabled &&
                    cfg.autoGenrePresetMode &&
                    !dspEngine.isCallActiveFlow.value &&
                    frame.isAudioActive &&
                    !frame.isUsingFallbackSynthesis
                ) {
                    val matchedId = autoPresetClassifier.evaluate(
                        frame = frame,
                        currentPresetId = cfg.activePresetId,
                        activeBands = cfg.bands,
                        bassBoostPercent = cfg.bassBoostPercent,
                        dspEnabled = cfg.dspEnabled,
                        nowMs = SystemClock.elapsedRealtime(),
                        autoEqProfileId = cfg.autoEqProfileId,
                        subBassPunchPercent = cfg.subBassPunchPercent,
                        fidelityEnhancerPercent = cfg.fidelityEnhancerPercent
                    )
                    if (matchedId != null && matchedId != cfg.activePresetId) {
                        repository.applyAutoDetectedPreset(matchedId)
                    }
                }
            }
        }
    }

    @Synchronized
    fun ensureSessionActive() {
        if (isSessionActive) return
        isSessionActive = true
        val cfg = repository.configFlow.value
        deviceMonitor.start()
        dspEngine.resumeSession(cfg)
        visualizerEngine.onConfigChanged(cfg)
        visualizerEngine.setSessionSuspended(false)
    }

    @Synchronized
    fun onSwipedFromRecents() {
        isSessionActive = false
        uiSoundController.stopPreview(dspEngine)
        visualizerEngine.forceStopAll()
        dspEngine.stopAndReleaseAllImmediate()
        deviceMonitor.stop()
    }
}
