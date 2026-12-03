package com.equiliser.dsp.audio

import com.equiliser.dsp.model.VisualizerFrame
import kotlin.math.max

/**
 * Real-time spectral genre & content classifier for Smart Auto Preset Mode.
 *
 * Inspects the 32 logarithmic FFT bins (24 Hz – 17.5 kHz) and band energies from
 * [VisualizerFrame], smooths spectral ratios with an exponential moving average,
 * and requires sustained candidate agreement plus a cooldown window before switching
 * presets so brief drum fills or vocal pauses never cause erratic preset flickering.
 */
class SmartAutoPresetClassifier(
    private val minSwitchIntervalMs: Long = 4500L,
    private val requiredConfirmations: Int = 8
) {
    private var emaSubBass = 0.20f
    private var emaMidBass = 0.20f
    private var emaVocalMid = 0.28f
    private var emaPresence = 0.18f
    private var emaAir = 0.14f
    private var emaRms = 0.15f
    private var initialized = false

    private var candidatePresetId: String? = null
    private var candidateStreak: Int = 0
    private var lastSwitchTimeMs: Long = 0L

    @Synchronized
    fun reset() {
        initialized = false
        candidatePresetId = null
        candidateStreak = 0
    }

    /**
     * Evaluates an active [VisualizerFrame] and returns a target built-in preset ID
     * only when a new genre/audio profile is confidently sustained, or `null` if the
     * current preset should remain active.
     */
    @Synchronized
    fun evaluate(
        frame: VisualizerFrame,
        currentPresetId: String,
        nowMs: Long
    ): String? {
        if (!frame.isAudioActive || frame.isUsingFallbackSynthesis) return null
        val bins = frame.spectrum
        if (bins.size < 32) return null

        val subBass = avgRange(bins, 0, 5)          // ~24 – 95 Hz
        val midBass = avgRange(bins, 6, 10)         // ~95 – 300 Hz
        val vocalMid = avgRange(bins, 11, 21)       // ~300 Hz – 3.5 kHz
        val presence = avgRange(bins, 22, 26)       // ~3.5 – 8 kHz
        val air = avgRange(bins, 27, 31)            // ~8 – 17.5 kHz

        val total = subBass + midBass + vocalMid + presence + air
        if (total < 0.08f) return null

        val rSub = subBass / total
        val rMidBass = midBass / total
        val rVocal = vocalMid / total
        val rPres = presence / total
        val rAir = air / total
        val rms = max(frame.overallRms, total / 5f)

        if (!initialized) {
            emaSubBass = rSub
            emaMidBass = rMidBass
            emaVocalMid = rVocal
            emaPresence = rPres
            emaAir = rAir
            emaRms = rms
            initialized = true
        } else {
            val alpha = 0.18f
            emaSubBass += alpha * (rSub - emaSubBass)
            emaMidBass += alpha * (rMidBass - emaMidBass)
            emaVocalMid += alpha * (rVocal - emaVocalMid)
            emaPresence += alpha * (rPres - emaPresence)
            emaAir += alpha * (rAir - emaAir)
            emaRms += alpha * (rms - emaRms)
        }

        val detected = classifyRatios(
            sub = emaSubBass,
            midBass = emaMidBass,
            vocal = emaVocalMid,
            presence = emaPresence,
            air = emaAir,
            rms = emaRms
        )

        if (detected == currentPresetId) {
            candidatePresetId = null
            candidateStreak = 0
            return null
        }

        if (detected == candidatePresetId) {
            candidateStreak++
        } else {
            candidatePresetId = detected
            candidateStreak = 1
        }

        if (candidateStreak < requiredConfirmations) return null
        if (lastSwitchTimeMs > 0L && (nowMs - lastSwitchTimeMs) < minSwitchIntervalMs) return null

        lastSwitchTimeMs = nowMs
        candidatePresetId = null
        candidateStreak = 0
        return detected
    }

    companion object {
        fun classifyRatios(
            sub: Float,
            midBass: Float,
            vocal: Float,
            presence: Float,
            air: Float,
            rms: Float
        ): String {
            // 1. Speech / Podcast / Lecture: dominant vocal band, minimal sub-bass & upper air
            if (vocal >= 0.44f && sub < 0.14f && air < 0.13f) {
                return "podcast_clear_speech"
            }
            // 2. Heavy 808 / Hip-Hop / Trap: massive sub-bass dominance over upper air
            if (sub >= 0.34f && sub > air * 1.75f) {
                return "sub_bass_cannon_808"
            }
            // 3. Club / EDM / Dance: strong sub+mid-bass punch paired with crisp hi-hat air
            if ((sub + midBass) >= 0.45f && air >= 0.16f && rms >= 0.18f) {
                return "punchy_club_edm"
            }
            // 4. Rock / Metal: aggressive upper-mid guitar crunch + drum mid-bass + cymbal energy
            if (presence >= 0.24f && midBass >= 0.18f && air >= 0.14f) {
                return "rock_metal_clarity"
            }
            // 5. Acoustic / Ghazal / Unplugged: intimate vocals + airy string shimmer, light sub-bass
            if (vocal >= 0.29f && air >= 0.19f && sub < 0.18f) {
                return "acoustic_ghazal_unplugged"
            }
            // 6. Lo-Fi / Late Night Chill: gentle low-volume warmth with rolled-off highs
            if (rms < 0.16f && (sub + midBass) >= 0.42f && air < 0.13f) {
                return "lofi_chill_fletcher"
            }
            // 7. Bollywood / Pop / Vocal-Forward Melodic: strong vocals + warm rhythmic percussion
            if (vocal >= 0.31f && (sub + midBass) >= 0.30f) {
                return "bollywood_hindi_vocals"
            }
            // 8. Cinematic / Wide Dynamic Soundtrack: deep LFE sub-bass + clear dialogue mids
            if (sub >= 0.24f && vocal >= 0.25f && presence >= 0.17f) {
                return "dolby_cinema_pro"
            }
            // 9. Balanced Reference Music
            return "harman_over_ear_2018"
        }

        private fun avgRange(arr: FloatArray, start: Int, endInclusive: Int): Float {
            var sum = 0f
            var count = 0
            for (i in start..endInclusive.coerceAtMost(arr.lastIndex)) {
                sum += arr[i].coerceAtLeast(0f)
                count++
            }
            return if (count > 0) sum / count else 0f
        }
    }
}
