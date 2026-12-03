package com.equiliser.dsp

import android.app.Application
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
        repository = EquiliserRepository(this)
        dspEngine = DspEngineManager(this)
        visualizerEngine = AudioVisualizerEngine(this, dspEngine)
        uiSoundController = UiSoundAndPreviewController(this)
        deviceMonitor = AudioDeviceMonitor(this) { newProfile ->
            if (isSessionActive) {
                appScope.launch {
                    if (repository.configFlow.value.autoGenrePresetMode) {
                        // Start cleanly from Studio Reference Baseline whenever a new audio device connects
                        val baseline = autoAdaptiveController.reset()
                        dspEngine.applyAdaptiveBandOffsets(
                            offsetsDb = baseline.bandOffsetsDb,
                            modeLabel = baseline.modeLabel,
                            commitToDsp = true
                        )
                    } else {
                        repository.onOutputDeviceChanged(newProfile)
                    }
                }
            }
        }

        val initialCfg = repository.configFlow.value
        if (initialCfg.permanentBackgroundMode) {
            ensureSessionActive()
        }

        appScope.launch {
            repository.configFlow.collect { cfg ->
                if (!cfg.autoGenrePresetMode) {
                    autoPresetClassifier.reset()
                    autoAdaptiveController.reset()
                    dspEngine.clearAdaptiveBandOffsets()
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
                if (isSessionActive && cfg.dspEnabled && cfg.autoGenrePresetMode) {
                    // On playback start/stop transitions, smoothly anchor back to clean Studio Reference Baseline
                    val baseline = autoAdaptiveController.reset()
                    dspEngine.applyAdaptiveBandOffsets(
                        offsetsDb = baseline.bandOffsetsDb,
                        modeLabel = if (playing) baseline.modeLabel else "Studio Baseline (Standby)",
                        commitToDsp = true
                    )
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
                if (isSessionActive && cfg.dspEnabled && cfg.autoGenrePresetMode && !dspEngine.isCallActiveFlow.value) {
                    val result = autoAdaptiveController.process(
                        frame = frame,
                        nowMs = SystemClock.elapsedRealtime()
                    )
                    if (result != null) {
                        dspEngine.applyAdaptiveBandOffsets(
                            offsetsDb = result.bandOffsetsDb,
                            modeLabel = result.modeLabel,
                            commitToDsp = result.shouldCommitToDsp
                        )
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
