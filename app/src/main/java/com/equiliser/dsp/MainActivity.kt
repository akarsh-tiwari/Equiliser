package com.equiliser.dsp

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.audiofx.AudioEffect
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.runtime.getValue
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.equiliser.dsp.service.EquiliserDspService
import com.equiliser.dsp.ui.EquiliserScreen
import com.equiliser.dsp.ui.theme.EquiliserTheme
import com.equiliser.dsp.viewmodel.EquiliserViewModel

class MainActivity : ComponentActivity() {

    private val viewModel: EquiliserViewModel by viewModels()

    private val runtimePermissionsLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) {
        viewModel.refreshEnvironment(this)
        val cfg = (application as EquiliserApp).repository.configFlow.value
        if (cfg.dspEnabled || cfg.edgeLightingEnabled) {
            EquiliserDspService.ensureRunning(this)
        }
    }

    private val recordAudioPermissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        viewModel.refreshEnvironment(this)
        if (granted) {
            viewModel.showBanner("Live hardware FFT audio capture enabled")
        } else {
            viewModel.showBanner("Using smart EQ-reactive visualizer pulse")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.BLACK),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.BLACK)
        )
        super.onCreate(savedInstanceState)

        handleIncomingAudioEffectIntent(intent)
        requestStartupPermissionsAndStartService()

        setContent {
            EquiliserTheme {
                val state by viewModel.uiState.collectAsStateWithLifecycle()
                val bannerMessage by viewModel.bannerMessage.collectAsStateWithLifecycle()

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
        viewModel.setUiForegroundVisible(true)
    }

    override fun onResume() {
        super.onResume()
        viewModel.refreshEnvironment(this)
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
            val session = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
            val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME) ?: callingPackage
            if (session > 0) {
                (application as EquiliserApp).dspEngine.onAppAudioSessionOpened(session, pkg)
            }
            setResult(RESULT_OK)
        }
    }

    private fun requestStartupPermissionsAndStartService() {
        val needed = ArrayList<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                needed.add(Manifest.permission.POST_NOTIFICATIONS)
            }
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            needed.add(Manifest.permission.RECORD_AUDIO)
        }

        if (needed.isNotEmpty()) {
            runtimePermissionsLauncher.launch(needed.toTypedArray())
        }

        val cfg = (application as EquiliserApp).repository.configFlow.value
        if (cfg.dspEnabled || cfg.edgeLightingEnabled) {
            EquiliserDspService.ensureRunning(this)
        }
    }
}
