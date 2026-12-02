package com.equiliser.dsp.audio

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.media.audiofx.AudioEffect
import android.provider.Settings
import com.equiliser.dsp.model.DolbyConflictStatus

/**
 * Detects Motorola Moto G82 / Android 12–13 built-in Dolby Atmos packages and registered
 * Dolby DAX AudioEffects so the user can turn off Dolby Atmos and prevent double-DSP distortion.
 */
object DolbyConflictDetector {

    private val KNOWN_DOLBY_PACKAGES = listOf(
        "com.motorola.dolby.dolbyui",
        "com.dolby.daxservice",
        "com.motorola.dolby.dolbyservice",
        "com.dolby.daxappui",
        "com.motorola.audioeffects"
    )

    fun inspect(context: Context): DolbyConflictStatus {
        val pm = context.packageManager
        var foundPkg: String? = null
        var foundLabel = "Dolby Atmos"

        for (pkg in KNOWN_DOLBY_PACKAGES) {
            val appInfo = runCatching {
                pm.getApplicationInfo(pkg, 0)
            }.getOrNull() ?: continue

            val isEnabled = appInfo.enabled &&
                (appInfo.flags and ApplicationInfo.FLAG_STOPPED) == 0
            if (isEnabled) {
                foundPkg = pkg
                val rawLabel = runCatching { pm.getApplicationLabel(appInfo).toString() }.getOrNull()
                if (!rawLabel.isNullOrBlank()) {
                    foundLabel = rawLabel
                }
                break
            }
        }

        val hasDolbyEffectDescriptor = runCatching {
            AudioEffect.queryEffects()?.any { desc ->
                val name = (desc.name ?: "") + " " + (desc.implementor ?: "")
                name.contains("dolby", ignoreCase = true) || name.contains("dax", ignoreCase = true)
            } == true
        }.getOrDefault(false)

        if (foundPkg == null && !hasDolbyEffectDescriptor) {
            return DolbyConflictStatus(isDetected = false)
        }

        val detailMsg = if (foundPkg != null) {
            "Detected active Motorola $foundLabel ($foundPkg). Turn off Dolby Atmos or set it to Flat/Music Off when using Equiliser to prevent double-EQ clipping."
        } else {
            "Detected system Dolby DAX AudioEffect module. Disable system Dolby Atmos in Sound Settings to avoid double-DSP coloration."
        }

        return DolbyConflictStatus(
            isDetected = true,
            packageName = foundPkg,
            label = foundLabel,
            details = detailMsg
        )
    }

    fun launchDolbyOrSoundSettings(context: Context) {
        val pm = context.packageManager

        // 1. Try launching Motorola Dolby Atmos UI directly
        for (pkg in listOf("com.motorola.dolby.dolbyui", "com.dolby.daxappui")) {
            val launchIntent = pm.getLaunchIntentForPackage(pkg)?.apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (launchIntent != null && runCatching { context.startActivity(launchIntent) }.isSuccess) {
                return
            }
        }

        // 2. Try explicit Motorola Dolby Settings activity if exposed
        val explicitDolby = Intent().apply {
            setClassName("com.motorola.dolby.dolbyui", "com.motorola.dolby.dolbyui.MainActivity")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (pm.resolveActivity(explicitDolby, PackageManager.MATCH_DEFAULT_ONLY) != null) {
            if (runCatching { context.startActivity(explicitDolby) }.isSuccess) return
        }

        // 3. Fallback cleanly to Android Sound & Vibration Settings
        val soundSettings = Intent(Settings.ACTION_SOUND_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching { context.startActivity(soundSettings) }.onFailure {
            val rootSettings = Intent(Settings.ACTION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { context.startActivity(rootSettings) }
        }
    }
}
