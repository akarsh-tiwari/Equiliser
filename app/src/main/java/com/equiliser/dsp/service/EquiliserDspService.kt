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
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.equiliser.dsp.EquiliserApp
import com.equiliser.dsp.MainActivity
import com.equiliser.dsp.R
import com.equiliser.dsp.overlay.EdgeLightingOverlayController
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch

/**
 * Lifecycle-aware Audio DSP & Edge Overlay coordinator:
 * - Default (`permanentBackgroundMode == false`):
 *   Runs as a plain started Service with ZERO foreground promotion and ZERO notifications.
 *   Swiping Equiliser from Recents triggers [onTaskRemoved], immediately detaching any overlay,
 *   stopping the Visualizer, releasing all `DynamicsProcessing` & `Virtualizer` effects, and stopping the service.
 * - Opt-in (`permanentBackgroundMode == true`):
 *   Promotes via silent `IMPORTANCE_MIN` + `VISIBILITY_SECRET` channel (and since `POST_NOTIFICATIONS`
 *   is omitted from AndroidManifest, Android 13+ suppresses shade visibility as well) and survives Recents swipe.
 */
class EquiliserDspService : Service() {

    companion object {
        const val CHANNEL_ID_STEALTH = "equiliser_dsp_silent_none_channel"
        private const val LEGACY_CHANNEL_ID_STANDARD = "equiliser_dsp_foreground_channel"
        private const val LEGACY_CHANNEL_ID_STEALTH = "equiliser_dsp_stealth_channel"
        const val NOTIFICATION_ID = 4102

        const val ACTION_START_OR_SYNC = "com.equiliser.dsp.action.START_OR_SYNC"
        const val ACTION_STOP_SERVICE = "com.equiliser.dsp.action.STOP_SERVICE"
        const val ACTION_SESSION_OPENED = "com.equiliser.dsp.action.SESSION_OPENED"
        const val ACTION_SESSION_CLOSED = "com.equiliser.dsp.action.SESSION_CLOSED"

        const val EXTRA_SESSION_ID = "extra_session_id"
        const val EXTRA_PACKAGE_NAME = "extra_package_name"
        const val EXTRA_FROM_BACKGROUND_START = "extra_from_background_start"

        fun ensureRunning(
            context: Context,
            permanentBackground: Boolean,
            fromBackgroundReceiver: Boolean = false
        ) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, EquiliserDspService::class.java).apply {
                action = ACTION_START_OR_SYNC
                putExtra(EXTRA_FROM_BACKGROUND_START, fromBackgroundReceiver)
            }
            if (fromBackgroundReceiver && permanentBackground) {
                runCatching {
                    ContextCompat.startForegroundService(appCtx, intent)
                }
            } else {
                // Start cleanly as notification-free service when UI or in-process context is active
                runCatching {
                    appCtx.startService(intent)
                }.onFailure {
                    if (permanentBackground) {
                        val fgIntent = Intent(intent).putExtra(EXTRA_FROM_BACKGROUND_START, true)
                        runCatching { ContextCompat.startForegroundService(appCtx, fgIntent) }
                    }
                }
            }
        }

        fun clearAllNotifications(context: Context) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            runCatching {
                nm.cancel(NOTIFICATION_ID)
                nm.cancelAll()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    nm.deleteNotificationChannel(LEGACY_CHANNEL_ID_STANDARD)
                    nm.deleteNotificationChannel(LEGACY_CHANNEL_ID_STEALTH)
                }
            }
        }
    }

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var configSyncJob: Job? = null
    private var overlayJob: Job? = null
    private var receiverRegistered = false
    private var screenReceiverRegistered = false
    private var isForegroundPromoted = false
    private lateinit var edgeOverlayController: EdgeLightingOverlayController

    private val screenStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val app = application as EquiliserApp
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    app.visualizerEngine.setScreenInteractive(false)
                    if (::edgeOverlayController.isInitialized) {
                        edgeOverlayController.detach()
                    }
                }
                Intent.ACTION_SCREEN_ON -> {
                    app.visualizerEngine.setScreenInteractive(true)
                }
            }
        }
    }

    private val dynamicSessionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val act = intent?.action ?: return
            val app = application as EquiliserApp
            if (!app.isSessionActive && !app.repository.configFlow.value.permanentBackgroundMode) {
                return
            }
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
        clearAllNotifications(this)
        registerDynamicAudioReceiver()
        registerScreenStateReceiver()

        val app = application as EquiliserApp
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        app.visualizerEngine.setScreenInteractive(pm?.isInteractive ?: true)
        edgeOverlayController = EdgeLightingOverlayController(this)

        val initialCfg = app.repository.configFlow.value
        if (initialCfg.permanentBackgroundMode && initialCfg.dspEnabled) {
            app.ensureSessionActive()
        }

        configSyncJob = serviceScope.launch {
            app.repository.configFlow.collect { cfg ->
                if (!cfg.dspEnabled) {
                    if (::edgeOverlayController.isInitialized) {
                        edgeOverlayController.detach()
                    }
                    demoteForegroundAndClearNotifications()
                    stopSelf()
                } else if (cfg.permanentBackgroundMode) {
                    app.ensureSessionActive()
                } else {
                    demoteForegroundAndClearNotifications()
                }
            }
        }

        overlayJob = serviceScope.launch {
            combine(
                app.repository.configFlow,
                app.visualizerEngine.frameFlow,
                app.visualizerEngine.uiVisibleFlow,
                app.visualizerEngine.screenInteractiveFlow
            ) { cfg, frame, uiVisible, screenInteractive ->
                OverlaySyncState(cfg, frame, uiVisible, screenInteractive)
            }.collect { st ->
                edgeOverlayController.sync(
                    config = st.config,
                    frame = st.frame,
                    uiVisible = st.uiVisible,
                    sessionActive = app.isSessionActive,
                    screenInteractive = st.screenInteractive
                )
            }
        }
    }

    private data class OverlaySyncState(
        val config: com.equiliser.dsp.model.PersistedDspConfig,
        val frame: com.equiliser.dsp.model.VisualizerFrame,
        val uiVisible: Boolean,
        val screenInteractive: Boolean
    )

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val app = application as EquiliserApp
        val cfg = app.repository.configFlow.value

        if (intent?.getBooleanExtra(EXTRA_FROM_BACKGROUND_START, false) == true && cfg.permanentBackgroundMode) {
            ensureStealthChannel()
            promoteForeground(buildStealthNotification())
        }

        if (!cfg.dspEnabled || (!app.isSessionActive && !cfg.permanentBackgroundMode)) {
            if (::edgeOverlayController.isInitialized) {
                edgeOverlayController.detach()
            }
            demoteForegroundAndClearNotifications()
            stopSelf()
            return START_NOT_STICKY
        }

        when (intent?.action) {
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
                shutdownCompletely()
                return START_NOT_STICKY
            }
        }

        return if (cfg.permanentBackgroundMode) START_STICKY else START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        val app = application as EquiliserApp
        val cfg = app.repository.configFlow.value
        if (!cfg.permanentBackgroundMode) {
            shutdownCompletely()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        configSyncJob?.cancel()
        overlayJob?.cancel()
        if (::edgeOverlayController.isInitialized) {
            edgeOverlayController.detach()
        }
        if (receiverRegistered) {
            receiverRegistered = false
            runCatching { unregisterReceiver(dynamicSessionReceiver) }
        }
        if (screenReceiverRegistered) {
            screenReceiverRegistered = false
            runCatching { unregisterReceiver(screenStateReceiver) }
        }
        if (!(application as EquiliserApp).repository.configFlow.value.permanentBackgroundMode) {
            clearAllNotifications(this)
        }
        serviceScope.cancel()
        super.onDestroy()
    }

    private fun shutdownCompletely() {
        configSyncJob?.cancel()
        overlayJob?.cancel()
        if (::edgeOverlayController.isInitialized) {
            edgeOverlayController.detach()
        }
        (application as EquiliserApp).onSwipedFromRecents()
        demoteForegroundAndClearNotifications()
        stopSelf()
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

    private fun registerScreenStateReceiver() {
        if (screenReceiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        ContextCompat.registerReceiver(
            this,
            screenStateReceiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
        screenReceiverRegistered = true
    }

    private fun promoteForeground(notification: Notification) {
        runCatching {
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
            isForegroundPromoted = true
        }
    }

    private fun demoteForegroundAndClearNotifications() {
        if (isForegroundPromoted) {
            isForegroundPromoted = false
            runCatching {
                ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            }
        }
        clearAllNotifications(this)
    }

    private fun ensureStealthChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val stealthChannel = NotificationChannel(
                CHANNEL_ID_STEALTH,
                getString(R.string.notif_stealth_channel_name),
                NotificationManager.IMPORTANCE_NONE
            ).apply {
                description = getString(R.string.notif_stealth_channel_desc)
                setShowBadge(false)
                enableVibration(false)
                enableLights(false)
                setSound(null, null)
                lockscreenVisibility = Notification.VISIBILITY_SECRET
            }
            nm.createNotificationChannel(stealthChannel)
        }
    }

    private fun buildStealthNotification(): Notification {
        val openAppPending = PendingIntent.getActivity(
            this,
            100,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID_STEALTH)
            .setSmallIcon(R.drawable.ic_stealth_pixel)
            .setContentTitle("")
            .setContentText("")
            .setShowWhen(false)
            .setContentIntent(openAppPending)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setVisibility(NotificationCompat.VISIBILITY_SECRET)
            .build()
    }
}
