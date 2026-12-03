package com.equiliser.dsp.audio

import com.equiliser.dsp.model.EqBandConfig
import com.equiliser.dsp.model.VisualizerFrame
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.sqrt

/**
 * De-biased, linear-power multi-preset audio genre & content classifier for Smart Auto Mode.
 *
 * Fixes three classic pitfalls of naive visualizer-based auto-EQ:
 * 1. Unpacks `AudioVisualizerEngine`'s log10 + pink-tilt 0..1 bins back into linear acoustic energy.
 * 2. Subtracts the currently active 10-band EQ & Bass Boost curve before feature extraction so the
 *    currently active preset never creates a self-reinforcing feedback lock.
 * 3. Combines 5-band spectral deviations from neutral music with rhythmic beat/transient punch
 *    (`emaPunch`) and scores 12 distinct built-in presets via weighted prototype distance.
 */
class SmartAutoPresetClassifier(
    private val minSwitchIntervalMs: Long = 3500L,
    private val requiredConfirmations: Int = 6
) {
    private var emaSub = 0.22f
    private var emaMidBass = 0.22f
    private var emaVocal = 0.24f
    private var emaPresence = 0.17f
    private var emaAir = 0.15f
    private var emaLevel = 0.25f
    private var fastSub = 0.22f
    private var emaPunch = 0.04f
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

    @Synchronized
    fun evaluate(
        frame: VisualizerFrame,
        currentPresetId: String,
        activeBands: List<EqBandConfig>,
        bassBoostPercent: Float,
        dspEnabled: Boolean,
        nowMs: Long
    ): String? {
        if (!frame.isAudioActive || frame.isUsingFallbackSynthesis) return null
        val bins = frame.spectrum
        if (bins.size < 32) return null

        // 1. Recover linear acoustic magnitude & remove pink-noise tilt applied in AudioVisualizerEngine
        val linearBins = FloatArray(32)
        var rawPeak = 0f
        for (b in 0 until 32) {
            val v = bins[b].coerceIn(0f, 1f)
            if (v > rawPeak) rawPeak = v
            val tilt = 1.0f + (b.toFloat() / 32f) * 0.85f
            val lin = ((10.0.pow((v * 2.1f).toDouble()).toFloat() - 1.0f).coerceAtLeast(0f)) / tilt
            linearBins[b] = lin
        }
        if (rawPeak < 0.06f) return null

        // 2. De-bias active EQ gains so current preset cannot lock itself via post-EQ loopback
        val appliedSubDb = if (dspEnabled) {
            avgBandGain(activeBands, 0, 1) + (bassBoostPercent.coerceIn(0f, 100f) / 100f) * 6.0f
        } else 0f
        val appliedMidBassDb = if (dspEnabled) avgBandGain(activeBands, 2, 3) else 0f
        val appliedVocalDb = if (dspEnabled) avgBandGain(activeBands, 4, 6) else 0f
        val appliedPresDb = if (dspEnabled) avgBandGain(activeBands, 7, 7) else 0f
        val appliedAirDb = if (dspEnabled) avgBandGain(activeBands, 8, 9) else 0f

        val subLin = avgRange(linearBins, 0, 5) / dbToLin(appliedSubDb * 0.75f)
        val midBassLin = avgRange(linearBins, 6, 10) / dbToLin(appliedMidBassDb * 0.75f)
        val vocalLin = avgRange(linearBins, 11, 21) / dbToLin(appliedVocalDb * 0.75f)
        val presLin = avgRange(linearBins, 22, 26) / dbToLin(appliedPresDb * 0.75f)
        val airLin = avgRange(linearBins, 27, 31) / dbToLin(appliedAirDb * 0.75f)

        // Compress mildly with sqrt (amplitude-like perceptual loudness) so one spike doesn't swamp all bands
        val pSub = sqrt(subLin.coerceAtLeast(0f))
        val pMid = sqrt(midBassLin.coerceAtLeast(0f))
        val pVoc = sqrt(vocalLin.coerceAtLeast(0f))
        val pPres = sqrt(presLin.coerceAtLeast(0f))
        val pAir = sqrt(airLin.coerceAtLeast(0f))

        val sum = pSub + pMid + pVoc + pPres + pAir
        if (sum < 0.05f) return null

        val rSub = pSub / sum
        val rMid = pMid / sum
        val rVoc = pVoc / sum
        val rPres = pPres / sum
        val rAir = pAir / sum
        val level = max(frame.overallRms, rawPeak * 0.55f).coerceIn(0f, 1f)

        if (!initialized) {
            emaSub = rSub
            emaMidBass = rMid
            emaVocal = rVoc
            emaPresence = rPres
            emaAir = rAir
            emaLevel = level
            fastSub = rSub
            emaPunch = 0.04f
            initialized = true
        } else {
            fastSub += 0.45f * (rSub - fastSub)
            val instPunch = abs(fastSub - emaSub)
            emaPunch += 0.22f * (instPunch - emaPunch)

            val a = 0.16f
            emaSub += a * (rSub - emaSub)
            emaMidBass += a * (rMid - emaMidBass)
            emaVocal += a * (rVoc - emaVocal)
            emaPresence += a * (rPres - emaPresence)
            emaAir += a * (rAir - emaAir)
            emaLevel += a * (level - emaLevel)
        }

        val detected = classifyProfile(
            sub = emaSub,
            midBass = emaMidBass,
            vocal = emaVocal,
            presence = emaPresence,
            air = emaAir,
            punch = emaPunch,
            level = emaLevel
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
        private data class GenrePrototype(
            val presetId: String,
            val sub: Float,
            val midBass: Float,
            val vocal: Float,
            val presence: Float,
            val air: Float,
            val punch: Float,
            val level: Float
        )

        // Calibrated prototypes across 12 built-in Equiliser presets (shares sum to ~1.0)
        private val PROTOTYPES = listOf(
            GenrePrototype("podcast_clear_speech",      sub = 0.10f, midBass = 0.16f, vocal = 0.42f, presence = 0.21f, air = 0.11f, punch = 0.02f, level = 0.22f),
            GenrePrototype("sub_bass_cannon_808",       sub = 0.36f, midBass = 0.24f, vocal = 0.17f, presence = 0.12f, air = 0.11f, punch = 0.07f, level = 0.34f),
            GenrePrototype("punchy_club_edm",           sub = 0.29f, midBass = 0.23f, vocal = 0.16f, presence = 0.14f, air = 0.18f, punch = 0.07f, level = 0.36f),
            GenrePrototype("rock_metal_clarity",        sub = 0.17f, midBass = 0.23f, vocal = 0.21f, presence = 0.23f, air = 0.16f, punch = 0.05f, level = 0.33f),
            GenrePrototype("acoustic_ghazal_unplugged", sub = 0.12f, midBass = 0.18f, vocal = 0.30f, presence = 0.19f, air = 0.21f, punch = 0.02f, level = 0.24f),
            GenrePrototype("lofi_chill_fletcher",       sub = 0.26f, midBass = 0.28f, vocal = 0.23f, presence = 0.13f, air = 0.10f, punch = 0.03f, level = 0.16f),
            GenrePrototype("sony_xm5_warm",             sub = 0.25f, midBass = 0.27f, vocal = 0.24f, presence = 0.13f, air = 0.11f, punch = 0.04f, level = 0.28f),
            GenrePrototype("bollywood_hindi_vocals",    sub = 0.21f, midBass = 0.22f, vocal = 0.30f, presence = 0.15f, air = 0.12f, punch = 0.05f, level = 0.29f),
            GenrePrototype("dolby_cinema_pro",          sub = 0.26f, midBass = 0.19f, vocal = 0.24f, presence = 0.17f, air = 0.14f, punch = 0.05f, level = 0.30f),
            GenrePrototype("competitive_gaming_fps",    sub = 0.11f, midBass = 0.15f, vocal = 0.23f, presence = 0.28f, air = 0.23f, punch = 0.05f, level = 0.26f),
            GenrePrototype("sennheiser_hd600_800s",     sub = 0.15f, midBass = 0.17f, vocal = 0.24f, presence = 0.21f, air = 0.23f, punch = 0.03f, level = 0.25f),
            GenrePrototype("harman_over_ear_2018",      sub = 0.21f, midBass = 0.21f, vocal = 0.24f, presence = 0.18f, air = 0.16f, punch = 0.03f, level = 0.26f)
        )

        fun classifyProfile(
            sub: Float,
            midBass: Float,
            vocal: Float,
            presence: Float,
            air: Float,
            punch: Float = 0.04f,
            level: Float = 0.26f
        ): String {
            var bestId = "harman_over_ear_2018"
            var bestDist = Float.MAX_VALUE
            for (proto in PROTOTYPES) {
                val dSub = (sub - proto.sub) * 2.4f
                val dMid = (midBass - proto.midBass) * 1.9f
                val dVoc = (vocal - proto.vocal) * 2.3f
                val dPres = (presence - proto.presence) * 2.1f
                val dAir = (air - proto.air) * 2.1f
                val dPunch = (punch - proto.punch) * 1.4f
                val dLevel = (level - proto.level) * 0.7f
                // Slight penalty on generic Harman so distinct genre matches win whenever close
                val genericPenalty = if (proto.presetId == "harman_over_ear_2018") 0.0045f else 0f
                val dist = dSub * dSub + dMid * dMid + dVoc * dVoc + dPres * dPres + dAir * dAir + dPunch * dPunch + dLevel * dLevel + genericPenalty
                if (dist < bestDist) {
                    bestDist = dist
                    bestId = proto.presetId
                }
            }
            return bestId
        }

        private fun dbToLin(db: Float): Float {
            return 10.0.pow((db.coerceIn(-12f, 15f) / 20f).toDouble()).toFloat().coerceAtLeast(0.25f)
        }

        private fun avgBandGain(bands: List<EqBandConfig>, startIdx: Int, endIdx: Int): Float {
            if (bands.isEmpty()) return 0f
            var sum = 0f
            var count = 0
            for (i in startIdx..endIdx.coerceAtMost(bands.lastIndex)) {
                val b = bands[i]
                if (b.enabled) sum += b.gainDb
                count++
            }
            return if (count > 0) sum / count else 0f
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
