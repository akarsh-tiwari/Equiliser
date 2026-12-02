package com.equiliser.dsp.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.audiofx.AudioEffect
import androidx.core.content.ContextCompat
import com.equiliser.dsp.EquiliserApp
import com.equiliser.dsp.service.EquiliserDspService

class AudioSessionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val app = context.applicationContext as? EquiliserApp ?: return

        when (action) {
            AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> {
                val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME)
                if (sessionId > 0) {
                    app.dspEngine.onAppAudioSessionOpened(sessionId, pkg)
                    if (app.repository.configFlow.value.dspEnabled) {
                        val svcIntent = Intent(context, EquiliserDspService::class.java).apply {
                            this.action = EquiliserDspService.ACTION_SESSION_OPENED
                            putExtra(EquiliserDspService.EXTRA_SESSION_ID, sessionId)
                            putExtra(EquiliserDspService.EXTRA_PACKAGE_NAME, pkg)
                        }
                        runCatching { ContextCompat.startForegroundService(context, svcIntent) }
                    }
                }
            }

            AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION -> {
                val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                if (sessionId > 0) {
                    app.dspEngine.onAppAudioSessionClosed(sessionId)
                }
            }

            Intent.ACTION_BOOT_COMPLETED -> {
                if (app.repository.configFlow.value.dspEnabled) {
                    EquiliserDspService.ensureRunning(context)
                }
            }
        }
    }
}
