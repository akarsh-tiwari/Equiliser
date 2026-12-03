package com.equiliser.dsp.security

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Debug
import com.equiliser.dsp.BuildConfig
import java.io.File
import java.security.MessageDigest

data class IntegrityReport(
    val validSignature: Boolean,
    val packageIntact: Boolean,
    val hookDetected: Boolean,
    val debuggerAttached: Boolean,
    val installerSource: String?
) {
    val isCompromised: Boolean
        get() = !validSignature || !packageIntact || hookDetected || debuggerAttached
}

/**
 * Runtime application integrity, signing certificate digest, and hook/debugger guard.
 * Strings and digests are XOR-masked at rest to resist casual static string inspection under R8 full mode.
 */
object RuntimeIntegrityGuard {

    private const val XOR_KEY: Int = 0x5A

    private val EXPECTED_PKG = byteArrayOf(
        0x39.toByte(), 0x35.toByte(), 0x37.toByte(), 0x74.toByte(), 0x3F.toByte(), 0x2B.toByte(),
        0x2F.toByte(), 0x33.toByte(), 0x36.toByte(), 0x33.toByte(), 0x29.toByte(), 0x3F.toByte(),
        0x28.toByte(), 0x74.toByte(), 0x3E.toByte(), 0x29.toByte(), 0x2A.toByte()
    )

    private val RELEASE_CERT_SHA256_MASKED = byteArrayOf(
        0xCF.toByte(), 0xD7.toByte(), 0x60.toByte(), 0xC7.toByte(), 0x00.toByte(), 0xBA.toByte(),
        0x7F.toByte(), 0xD3.toByte(), 0xA0.toByte(), 0x4E.toByte(), 0x4B.toByte(), 0x4A.toByte(),
        0x7B.toByte(), 0x77.toByte(), 0xAC.toByte(), 0x40.toByte(), 0x24.toByte(), 0x56.toByte(),
        0x25.toByte(), 0x08.toByte(), 0xF1.toByte(), 0xCF.toByte(), 0xF7.toByte(), 0x1F.toByte(),
        0x8A.toByte(), 0x7D.toByte(), 0xCE.toByte(), 0x5A.toByte(), 0xAC.toByte(), 0x41.toByte(),
        0x88.toByte(), 0xD5.toByte()
    )

    private val XPOSED_CLS = byteArrayOf(
        0x3E.toByte(), 0x3F.toByte(), 0x74.toByte(), 0x28.toByte(), 0x35.toByte(), 0x38.toByte(),
        0x2C.toByte(), 0x74.toByte(), 0x3B.toByte(), 0x34.toByte(), 0x3E.toByte(), 0x28.toByte(),
        0x35.toByte(), 0x33.toByte(), 0x3E.toByte(), 0x74.toByte(), 0x22.toByte(), 0x2A.toByte(),
        0x35.toByte(), 0x29.toByte(), 0x3F.toByte(), 0x3E.toByte(), 0x74.toByte(), 0x02.toByte(),
        0x2A.toByte(), 0x35.toByte(), 0x29.toByte(), 0x3F.toByte(), 0x3E.toByte(), 0x18.toByte(),
        0x28.toByte(), 0x33.toByte(), 0x3E.toByte(), 0x3D.toByte(), 0x3F.toByte()
    )

    private val FRIDA_TAG = byteArrayOf(
        0x3C.toByte(), 0x28.toByte(), 0x33.toByte(), 0x3E.toByte(), 0x3B.toByte()
    )

    private val SUBSTRATE_TAG = byteArrayOf(
        0x39.toByte(), 0x35.toByte(), 0x37.toByte(), 0x74.toByte(), 0x29.toByte(), 0x3B.toByte(),
        0x2F.toByte(), 0x28.toByte(), 0x33.toByte(), 0x31.toByte(), 0x74.toByte(), 0x29.toByte(),
        0x2F.toByte(), 0x38.toByte(), 0x29.toByte(), 0x2E.toByte(), 0x28.toByte(), 0x3B.toByte(),
        0x2E.toByte(), 0x3F.toByte()
    )

    private val PROC_MAPS = byteArrayOf(
        0x75.toByte(), 0x2A.toByte(), 0x28.toByte(), 0x35.toByte(), 0x39.toByte(), 0x75.toByte(),
        0x29.toByte(), 0x3F.toByte(), 0x36.toByte(), 0x3C.toByte(), 0x75.toByte(), 0x37.toByte(),
        0x3B.toByte(), 0x2A.toByte(), 0x29.toByte()
    )

    private val PROC_STATUS = byteArrayOf(
        0x75.toByte(), 0x2A.toByte(), 0x28.toByte(), 0x35.toByte(), 0x39.toByte(), 0x75.toByte(),
        0x29.toByte(), 0x3F.toByte(), 0x36.toByte(), 0x3C.toByte(), 0x75.toByte(), 0x29.toByte(),
        0x2E.toByte(), 0x3B.toByte(), 0x2E.toByte(), 0x2F.toByte(), 0x29.toByte()
    )

    private val TRACER_PREFIX = byteArrayOf(
        0x0E.toByte(), 0x28.toByte(), 0x3B.toByte(), 0x39.toByte(), 0x3F.toByte(), 0x28.toByte(),
        0x0A.toByte(), 0x33.toByte(), 0x3E.toByte(), 0x60.toByte()
    )

    @Volatile
    private var cachedReport: IntegrityReport? = null

    fun verify(context: Context): IntegrityReport {
        cachedReport?.let { return it }

        val pkgOk = context.packageName == decodeStr(EXPECTED_PKG)
        val sigOk = verifySignature(context)
        val debugActive = if (BuildConfig.DEBUG) {
            false
        } else {
            val flagDebuggable = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
            flagDebuggable || Debug.isDebuggerConnected() || Debug.waitingForDebugger() || hasTracerPid()
        }
        val hooksFound = if (BuildConfig.DEBUG) false else detectRuntimeHooks()
        val installer = readInstallerPackage(context)

        val report = IntegrityReport(
            validSignature = sigOk,
            packageIntact = pkgOk,
            hookDetected = hooksFound,
            debuggerAttached = debugActive,
            installerSource = installer
        )
        cachedReport = report
        return report
    }

    private fun verifySignature(context: Context): Boolean {
        return runCatching {
            val pm = context.packageManager
            val info = pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            val signingInfo = info.signingInfo ?: return false
            val certs = signingInfo.apkContentsSigners?.takeIf { it.isNotEmpty() }
                ?: signingInfo.signingCertificateHistory
                ?: return false

            if (BuildConfig.DEBUG) {
                return certs.isNotEmpty()
            }

            val expectedDigest = unmaskBytes(RELEASE_CERT_SHA256_MASKED)
            val sha256 = MessageDigest.getInstance("SHA-256")
            certs.any { sig ->
                val actual = sha256.digest(sig.toByteArray())
                MessageDigest.isEqual(actual, expectedDigest)
            }
        }.getOrDefault(false)
    }

    private fun hasTracerPid(): Boolean {
        return runCatching {
            val prefix = decodeStr(TRACER_PREFIX)
            val lines = File(decodeStr(PROC_STATUS)).bufferedReader().useLines { seq ->
                seq.firstOrNull { it.startsWith(prefix) }
            }
            val pid = lines?.substringAfter(prefix)?.trim()?.toIntOrNull() ?: 0
            pid != 0
        }.getOrDefault(false)
    }

    private fun detectRuntimeHooks(): Boolean {
        val classFound = runCatching {
            Class.forName(decodeStr(XPOSED_CLS))
            true
        }.getOrDefault(false)
        if (classFound) return true

        val frida = decodeStr(FRIDA_TAG)
        val substrate = decodeStr(SUBSTRATE_TAG)
        return runCatching {
            File(decodeStr(PROC_MAPS)).bufferedReader().useLines { lines ->
                lines.any { line ->
                    val lower = line.lowercase()
                    lower.contains(frida) || lower.contains(substrate)
                }
            }
        }.getOrDefault(false)
    }

    @Suppress("DEPRECATION")
    private fun readInstallerPackage(context: Context): String? {
        return runCatching {
            val pm = context.packageManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                pm.getInstallSourceInfo(context.packageName).installingPackageName
            } else {
                pm.getInstallerPackageName(context.packageName)
            }
        }.getOrNull()
    }

    private fun unmaskBytes(masked: ByteArray): ByteArray {
        val out = ByteArray(masked.size)
        for (i in masked.indices) {
            out[i] = (masked[i].toInt() xor XOR_KEY).toByte()
        }
        return out
    }

    private fun decodeStr(masked: ByteArray): String {
        return String(unmaskBytes(masked), Charsets.UTF_8)
    }
}
