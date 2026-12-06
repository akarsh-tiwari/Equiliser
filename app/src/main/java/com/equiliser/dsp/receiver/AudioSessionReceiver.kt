package com.equiliser.dsp.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.audiofx.AudioEffect
import androidx.core.content.ContextCompat
import com.equiliser.dsp.EquiliserApp
import com.equiliser.dsp.service.EquiliserDspService

/**
 * Listens for player audio sessions and boot events.
 * Respects user preference: ignores background session/boot wakeups unless either
 * the Equiliser app session is currently active OR `permanentBackgroundMode` is explicitly enabled.
 */
class AudioSessionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val app = context.applicationContext as? EquiliserApp ?: return
        val cfg = app.repository.configFlow.value

        when (action) {
            AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> {
                val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME)
                if (sessionId > 0) {
                    // Always remember session ID so turning Power ON later attaches immediately,
                    // but never wake service or enable DSP while dspEnabled is false.
                    app.dspEngine.onAppAudioSessionOpened(sessionId, pkg)
                    if (!cfg.dspEnabled || (!cfg.permanentBackgroundMode && !app.isSessionActive)) {
                        return
                    }
                    if (cfg.permanentBackgroundMode) {
                        app.ensureSessionActive()
                    }
                    if (cfg.permanentBackgroundMode) {
                        val svcIntent = Intent(context, EquiliserDspService::class.java).apply {
                            this.action = EquiliserDspService.ACTION_SESSION_OPENED
                            putExtra(EquiliserDspService.EXTRA_SESSION_ID, sessionId)
                            putExtra(EquiliserDspService.EXTRA_PACKAGE_NAME, pkg)
                            putExtra(EquiliserDspService.EXTRA_FROM_BACKGROUND_START, true)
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
                if (cfg.permanentBackgroundMode && cfg.dspEnabled) {
                    app.ensureSessionActive()
                    EquiliserDspService.ensureRunning(
                        context = context,
                        permanentBackground = true,
                        fromBackgroundReceiver = true
                    )
                }
            }
        }
    }
}
