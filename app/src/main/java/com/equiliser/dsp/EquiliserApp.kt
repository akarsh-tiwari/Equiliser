package com.equiliser.dsp

import android.app.Application
import com.equiliser.dsp.audio.AudioDeviceMonitor
import com.equiliser.dsp.audio.AudioVisualizerEngine
import com.equiliser.dsp.audio.DspEngineManager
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
                    repository.onOutputDeviceChanged(newProfile)
                }
            }
        }

        val initialCfg = repository.configFlow.value
        if (initialCfg.permanentBackgroundMode) {
            ensureSessionActive()
        }

        appScope.launch {
            repository.configFlow.collect { cfg ->
                if (cfg.permanentBackgroundMode && !isSessionActive) {
                    ensureSessionActive()
                }
                if (isSessionActive) {
                    dspEngine.applyConfig(cfg)
                    visualizerEngine.onConfigChanged(cfg)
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
