package com.equiliser.dsp.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.audiofx.AudioEffect
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.equiliser.dsp.EquiliserApp
import com.equiliser.dsp.MainActivity
import com.equiliser.dsp.R
import com.equiliser.dsp.audio.BiquadMath
import com.equiliser.dsp.model.ConnectedAudioOutput
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.overlay.EdgeLightingOverlayController
import com.equiliser.dsp.preset.BuiltInPresets
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch
import java.util.Locale

class EquiliserDspService : Service() {

    companion object {
        const val CHANNEL_ID_STANDARD = "equiliser_dsp_foreground_channel"
        const val CHANNEL_ID_STEALTH = "equiliser_dsp_stealth_channel"
        const val NOTIFICATION_ID = 4102

        const val ACTION_START_OR_SYNC = "com.equiliser.dsp.action.START_OR_SYNC"
        const val ACTION_TOGGLE_DSP = "com.equiliser.dsp.action.TOGGLE_DSP"
        const val ACTION_NEXT_PRESET = "com.equiliser.dsp.action.NEXT_PRESET"
        const val ACTION_STOP_SERVICE = "com.equiliser.dsp.action.STOP_SERVICE"
        const val ACTION_SESSION_OPENED = "com.equiliser.dsp.action.SESSION_OPENED"
        const val ACTION_SESSION_CLOSED = "com.equiliser.dsp.action.SESSION_CLOSED"

        const val EXTRA_SESSION_ID = "extra_session_id"
        const val EXTRA_PACKAGE_NAME = "extra_package_name"

        fun ensureRunning(context: Context) {
            val intent = Intent(context, EquiliserDspService::class.java).apply {
                action = ACTION_START_OR_SYNC
            }
            runCatching {
                ContextCompat.startForegroundService(context.applicationContext, intent)
            }
        }
    }

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var notificationJob: Job? = null
    private var overlayJob: Job? = null
    private var receiverRegistered = false
    private var lastStealthMode: Boolean? = null
    private lateinit var edgeOverlayController: EdgeLightingOverlayController

    private val dynamicSessionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val act = intent?.action ?: return
            val app = application as EquiliserApp
            when (act) {
                AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> {
                    val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                    val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME)
                    if (sessionId > 0) {
                        app.dspEngine.onAppAudioSessionOpened(sessionId, pkg)
                        app.visualizerEngine.refreshCaptureSession()
                    }
                }
                AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION -> {
                    val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                    if (sessionId > 0) {
                        app.dspEngine.onAppAudioSessionClosed(sessionId)
                        app.visualizerEngine.refreshCaptureSession()
                    }
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels()
        registerDynamicAudioReceiver()

        val app = application as EquiliserApp
        edgeOverlayController = EdgeLightingOverlayController(this)
        app.deviceMonitor.start()
        app.dspEngine.startCallbacks()

        val initialCfg = app.repository.configFlow.value
        lastStealthMode = initialCfg.stealthNotificationMode
        promoteForeground(
            buildDspNotification(
                config = initialCfg,
                output = app.deviceMonitor.currentOutput.value,
                sessionCount = app.dspEngine.activeSessions.value.size
            )
        )

        notificationJob = serviceScope.launch {
            combine(
                app.repository.configFlow,
                app.deviceMonitor.currentOutput,
                app.dspEngine.activeSessions
            ) { cfg, output, sessions ->
                Triple(cfg, output, sessions.size)
            }.collect { (cfg, output, sessionCount) ->
                val notif = buildDspNotification(cfg, output, sessionCount)
                if (lastStealthMode != cfg.stealthNotificationMode) {
                    lastStealthMode = cfg.stealthNotificationMode
                    promoteForeground(notif)
                } else {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.notify(NOTIFICATION_ID, notif)
                }
            }
        }

        overlayJob = serviceScope.launch {
            combine(
                app.repository.configFlow,
                app.visualizerEngine.frameFlow
            ) { cfg, frame ->
                cfg to frame
            }.collect { (cfg, frame) ->
                edgeOverlayController.sync(cfg, frame)
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val app = application as EquiliserApp
        when (intent?.action) {
            ACTION_TOGGLE_DSP -> {
                serviceScope.launch {
                    app.repository.updateConfig { it.copy(dspEnabled = !it.dspEnabled) }
                }
            }
            ACTION_NEXT_PRESET -> {
                serviceScope.launch {
                    val current = app.repository.configFlow.value
                    val allPresets = BuiltInPresets.ALL + current.customPresets
                    if (allPresets.isNotEmpty()) {
                        val idx = allPresets.indexOfFirst { it.id == current.activePresetId }
                        val next = allPresets[(idx + 1) % allPresets.size]
                        app.repository.applyPreset(next.id, app.deviceMonitor.currentOutput.value.profile)
                    }
                }
            }
            ACTION_SESSION_OPENED -> {
                val sid = intent.getIntExtra(EXTRA_SESSION_ID, -1)
                val pkg = intent.getStringExtra(EXTRA_PACKAGE_NAME)
                if (sid > 0) {
                    app.dspEngine.onAppAudioSessionOpened(sid, pkg)
                    app.visualizerEngine.refreshCaptureSession()
                }
            }
            ACTION_SESSION_CLOSED -> {
                val sid = intent.getIntExtra(EXTRA_SESSION_ID, -1)
                if (sid > 0) {
                    app.dspEngine.onAppAudioSessionClosed(sid)
                    app.visualizerEngine.refreshCaptureSession()
                }
            }
            ACTION_STOP_SERVICE -> {
                serviceScope.launch {
                    edgeOverlayController.detach()
                    app.repository.updateConfig { it.copy(dspEnabled = false, edgeLightingEnabled = false) }
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                }
                return START_NOT_STICKY
            }
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        notificationJob?.cancel()
        overlayJob?.cancel()
        if (::edgeOverlayController.isInitialized) {
            edgeOverlayController.detach()
        }
        if (receiverRegistered) {
            receiverRegistered = false
            runCatching { unregisterReceiver(dynamicSessionReceiver) }
        }
        serviceScope.cancel()
        super.onDestroy()
    }

    private fun registerDynamicAudioReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION)
            addAction(AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION)
        }
        ContextCompat.registerReceiver(
            this,
            dynamicSessionReceiver,
            filter,
            ContextCompat.RECEIVER_EXPORTED
        )
        receiverRegistered = true
    }

    private fun promoteForeground(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            // 1. Stealth Invisible Channel (IMPORTANCE_MIN, VISIBILITY_SECRET, zero sound/vibration/lights/badge)
            val stealthChannel = NotificationChannel(
                CHANNEL_ID_STEALTH,
                getString(R.string.notif_stealth_channel_name),
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = getString(R.string.notif_stealth_channel_desc)
                setShowBadge(false)
                enableVibration(false)
                enableLights(false)
                setSound(null, null)
                lockscreenVisibility = Notification.VISIBILITY_SECRET
            }
            nm.createNotificationChannel(stealthChannel)

            // 2. Optional Interactive Controls Channel (IMPORTANCE_LOW) when user disables Stealth Mode
            val standardChannel = NotificationChannel(
                CHANNEL_ID_STANDARD,
                getString(R.string.notif_channel_name),
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = getString(R.string.notif_channel_desc)
                setShowBadge(false)
                enableVibration(false)
                enableLights(false)
                setSound(null, null)
            }
            nm.createNotificationChannel(standardChannel)
        }
    }

    private fun buildDspNotification(
        config: PersistedDspConfig,
        output: ConnectedAudioOutput,
        sessionCount: Int
    ): Notification {
        val openAppPending = PendingIntent.getActivity(
            this,
            100,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Stealth Mode: Minimal IMPORTANCE_MIN + VISIBILITY_SECRET + transparent icon + blank title/content
        if (config.stealthNotificationMode) {
            return NotificationCompat.Builder(this, CHANNEL_ID_STEALTH)
                .setSmallIcon(R.drawable.ic_stealth_pixel)
                .setContentTitle("")
                .setContentText("")
                .setShowWhen(false)
                .setContentIntent(openAppPending)
                .setOngoing(config.dspEnabled || config.edgeLightingEnabled)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setPriority(NotificationCompat.PRIORITY_MIN)
                .setCategory(NotificationCompat.CATEGORY_SERVICE)
                .setVisibility(NotificationCompat.VISIBILITY_SECRET)
                .build()
        }

        // Standard Interactive Mode
        val app = application as EquiliserApp
        val presetName = app.repository.findPreset(config.activePresetId, config.customPresets)?.name
            ?: "Custom Curve"
        val presetBadge = if (config.isModifiedFromPreset) "$presetName *" else presetName

        val effPreamp = BiquadMath.effectivePreampDb(
            manualPreampDb = config.preampDb,
            autoPreamp = config.autoPreamp,
            bands = config.bands,
            bassBoostPercent = config.bassBoostPercent
        )

        val title = if (config.dspEnabled) {
            "DSP Active • $presetBadge"
        } else {
            "DSP Bypassed • $presetBadge"
        }

        val subtitle = buildString {
            append(output.deviceName)
            append(" • ")
            if (config.dspEnabled) {
                append("$sessionCount stream(s) • ")
                append(String.format(Locale.US, "%+.1f dB Pre", effPreamp))
            } else {
                append("Tap Turn On to resume processing")
            }
        }

        val togglePending = PendingIntent.getService(
            this,
            101,
            Intent(this, EquiliserDspService::class.java).apply {
                action = ACTION_TOGGLE_DSP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val nextPresetPending = PendingIntent.getService(
            this,
            102,
            Intent(this, EquiliserDspService::class.java).apply {
                action = ACTION_NEXT_PRESET
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val toggleLabel = if (config.dspEnabled) "Turn Off" else "Turn On"

        return NotificationCompat.Builder(this, CHANNEL_ID_STANDARD)
            .setSmallIcon(R.drawable.ic_equalizer_notif)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setShowWhen(false)
            .setContentIntent(openAppPending)
            .setOngoing(config.dspEnabled || config.edgeLightingEnabled)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(0, toggleLabel, togglePending)
            .addAction(0, "Next Preset", nextPresetPending)
            .build()
    }
}
