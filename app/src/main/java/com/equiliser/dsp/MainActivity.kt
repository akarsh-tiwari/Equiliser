package com.equiliser.dsp

import android.Manifest
import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ObjectAnimator
import android.content.Intent
import android.media.audiofx.AudioEffect
import android.os.Bundle
import android.view.View
import android.view.animation.DecelerateInterpolator
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.equiliser.dsp.security.RuntimeIntegrityGuard
import com.equiliser.dsp.service.EquiliserDspService
import com.equiliser.dsp.ui.EquiliserScreen
import com.equiliser.dsp.ui.theme.EquiliserTheme
import com.equiliser.dsp.ui.theme.resolveThemeTokens
import com.equiliser.dsp.viewmodel.EquiliserViewModel
import kotlin.system.exitProcess

class MainActivity : ComponentActivity() {

    private val viewModel: EquiliserViewModel by viewModels()

    private val recordAudioPermissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        viewModel.refreshEnvironment(this)
        if (granted) {
            viewModel.showBanner("Live hardware FFT audio capture enabled")
        } else {
            viewModel.showBanner("Using EQ-reactive visualizer pulse")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val splashScreen = installSplashScreen()
        splashScreen.setOnExitAnimationListener { splashProvider ->
            val iconView = splashProvider.iconView
            val fadeOut = ObjectAnimator.ofFloat(splashProvider.view, View.ALPHA, 1f, 0f).apply {
                duration = 220L
                interpolator = DecelerateInterpolator()
            }
            val scaleX = ObjectAnimator.ofFloat(iconView, View.SCALE_X, 1f, 1.08f).apply {
                duration = 220L
                interpolator = DecelerateInterpolator()
            }
            val scaleY = ObjectAnimator.ofFloat(iconView, View.SCALE_Y, 1f, 1.08f).apply {
                duration = 220L
                interpolator = DecelerateInterpolator()
            }
            fadeOut.addListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: Animator) {
                    splashProvider.remove()
                }
            })
            fadeOut.start()
            scaleX.start()
            scaleY.start()
        }

        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.BLACK),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.BLACK)
        )
        super.onCreate(savedInstanceState)

        val app = application as EquiliserApp
        if (!BuildConfig.DEBUG && RuntimeIntegrityGuard.verify(this).isCompromised) {
            finishAffinity()
            exitProcess(0)
        }

        app.ensureSessionActive()
        val initialCfg = app.repository.configFlow.value
        if (!initialCfg.permanentBackgroundMode) {
            EquiliserDspService.clearAllNotifications(this)
        }
        EquiliserDspService.ensureRunning(this, initialCfg.permanentBackgroundMode)

        handleIncomingAudioEffectIntent(intent)

        setContent {
            val state by viewModel.uiState.collectAsStateWithLifecycle()
            val bannerMessage by viewModel.bannerMessage.collectAsStateWithLifecycle()
            val isLightTheme = resolveThemeTokens(state.config).isLight

            LaunchedEffect(isLightTheme) {
                enableEdgeToEdge(
                    statusBarStyle = if (isLightTheme) {
                        SystemBarStyle.light(android.graphics.Color.TRANSPARENT, android.graphics.Color.TRANSPARENT)
                    } else {
                        SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
                    },
                    navigationBarStyle = if (isLightTheme) {
                        SystemBarStyle.light(android.graphics.Color.TRANSPARENT, android.graphics.Color.TRANSPARENT)
                    } else {
                        SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
                    }
                )
            }

            EquiliserTheme(config = state.config) {
                val pickAutoEqLauncher = rememberLauncherForActivityResult(
                    contract = ActivityResultContracts.OpenDocument()
                ) { uri ->
                    if (uri != null) {
                        viewModel.importAutoEqFromUri(this@MainActivity, uri)
                    }
                }

                val createBackupLauncher = rememberLauncherForActivityResult(
                    contract = ActivityResultContracts.CreateDocument("application/json")
                ) { uri ->
                    if (uri != null) {
                        viewModel.exportJsonBackupToUri(this@MainActivity, uri)
                    }
                }

                val openBackupLauncher = rememberLauncherForActivityResult(
                    contract = ActivityResultContracts.OpenDocument()
                ) { uri ->
                    if (uri != null) {
                        viewModel.importJsonBackupFromUri(this@MainActivity, uri)
                    }
                }

                EquiliserScreen(
                    state = state,
                    bannerMessage = bannerMessage,
                    viewModel = viewModel,
                    onRequestRecordAudioPermission = {
                        recordAudioPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
                    },
                    onPickAutoEqTxt = {
                        pickAutoEqLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*"))
                    },
                    onCreateBackupJson = {
                        createBackupLauncher.launch("equiliser_presets_backup.json")
                    },
                    onOpenBackupJson = {
                        openBackupLauncher.launch(arrayOf("application/json", "text/*", "*/*"))
                    }
                )
            }
        }
    }

    override fun onStart() {
        super.onStart()
        val app = application as EquiliserApp
        app.ensureSessionActive()
        val cfg = app.repository.configFlow.value
        EquiliserDspService.ensureRunning(this, cfg.permanentBackgroundMode)
        viewModel.setUiForegroundVisible(true)
    }

    override fun onResume() {
        super.onResume()
        viewModel.setUiForegroundVisible(true)
        viewModel.refreshEnvironment(this)
    }

    override fun onPause() {
        viewModel.setUiForegroundVisible(false)
        super.onPause()
    }

    override fun onStop() {
        viewModel.setUiForegroundVisible(false)
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIncomingAudioEffectIntent(intent)
    }

    private fun handleIncomingAudioEffectIntent(intent: Intent?) {
        if (intent?.action == AudioEffect.ACTION_DISPLAY_AUDIO_EFFECT_CONTROL_PANEL) {
            val app = application as EquiliserApp
            app.ensureSessionActive()
            val session = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
            val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME) ?: callingPackage
            if (session > 0) {
                app.dspEngine.onAppAudioSessionOpened(session, pkg)
            }
            setResult(RESULT_OK)
        }
    }
}
