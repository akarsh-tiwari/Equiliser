package com.equiliser.dsp

import android.app.Application
import com.equiliser.dsp.audio.AudioDeviceMonitor
import com.equiliser.dsp.audio.AudioVisualizerEngine
import com.equiliser.dsp.audio.DspEngineManager
import com.equiliser.dsp.data.EquiliserRepository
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

    override fun onCreate() {
        super.onCreate()
        repository = EquiliserRepository(this)
        dspEngine = DspEngineManager(this)
        visualizerEngine = AudioVisualizerEngine(this, dspEngine)
        deviceMonitor = AudioDeviceMonitor(this) { newProfile ->
            appScope.launch {
                repository.onOutputDeviceChanged(newProfile)
            }
        }
        deviceMonitor.start()
        dspEngine.startCallbacks()

        appScope.launch {
            repository.configFlow.collect { cfg ->
                dspEngine.applyConfig(cfg)
                visualizerEngine.onConfigChanged(cfg)
            }
        }
    }
}
