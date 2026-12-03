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

data class AdaptiveEqFrameResult(
    val bandOffsetsDb: FloatArray,
    val modeLabel: String,
    val shouldCommitToDsp: Boolean
)

/**
 * Smart Auto-Adaptive EQ Engine (Studio Baseline + Real-Time Dynamic Balancing).
 *
 * - Starts at a clean, transparent 0.0 dB Studio Reference Baseline preserving the artist's mix.
 * - Continuously analyzes de-biased live frequency energy (lows/bass, mids/vocals, highs/treble)
 *   at ~5 Hz (200ms cadence) to keep battery impact near zero.
 * - Smoothly interpolates subtle, bounded EQ adjustments ([-2.2 dB, +2.6 dB]) using asymmetric
 *   attack/release damping and max slew-rate clamping so transitions feel completely natural
 *   without volume jumps, clipping, or bass-boost feedback lock.
 */
class AutoAdaptiveEqController(
    private val updateIntervalMs: Long = 200L
) {
    private val currentOffsets = FloatArray(10)
    private val lastCommittedOffsets = FloatArray(10)
    private val targetOffsets = FloatArray(10)

    private var emaSub = 0.20f
    private var emaMid = 0.20f
    private var emaVoc = 0.22f
    private var emaPres = 0.20f
    private var emaAir = 0.18f
    private var emaRms = 0.30f
    private var fastSub = 0.20f
    private var emaPunch = 0.02f
    private var initialized = false
    private var lastUpdateMs = 0L
    private var currentLabel = "Studio Reference Baseline"

    @Synchronized
    fun reset(): AdaptiveEqFrameResult {
        currentOffsets.fill(0f)
        lastCommittedOffsets.fill(0f)
        targetOffsets.fill(0f)
        initialized = false
        lastUpdateMs = 0L
        emaPunch = 0.02f
        currentLabel = "Studio Reference Baseline"
        return AdaptiveEqFrameResult(
            bandOffsetsDb = FloatArray(10),
            modeLabel = currentLabel,
            shouldCommitToDsp = true
        )
    }

    @Synchronized
    fun process(frame: VisualizerFrame, nowMs: Long): AdaptiveEqFrameResult? {
        if (lastUpdateMs > 0L && (nowMs - lastUpdateMs) < updateIntervalMs) {
            return null
        }
        lastUpdateMs = nowMs

        // On pause or synthetic fallback, smoothly relax back to 0.0 dB Studio Reference Baseline
        if (!frame.isAudioActive || frame.isUsingFallbackSynthesis || frame.spectrum.size < 32) {
            targetOffsets.fill(0f)
            currentLabel = if (frame.isAudioActive) "Studio Reference Baseline" else "Studio Baseline (Standby)"
            return interpolateAndCommit()
        }

        val bins = frame.spectrum
        var rawPeak = 0f
        val weightedBins = FloatArray(32)
        for (b in 0 until 32) {
            val v = bins[b].coerceIn(0f, 1f)
            if (v > rawPeak) rawPeak = v
            // Recover linear magnitude and apply perceptual pink-noise weighting (+3 dB/oct)
            val linear = (10.0.pow((v * 2.1).coerceIn(0.0, 2.2)).toFloat() - 1f).coerceAtLeast(0f)
            val pinkBalance = 0.65f + (b.toFloat() / 31f) * 1.15f
            weightedBins[b] = linear * pinkBalance
        }

        if (rawPeak < 0.05f) {
            targetOffsets.fill(0f)
            currentLabel = "Studio Baseline (Quiet)"
            return interpolateAndCommit()
        }

        // De-bias against our own currently applied adaptive offsets so the loop never self-locks
        val subDeBias = dbToLinear((currentOffsets[0] + currentOffsets[1]) * 0.5f)
        val midDeBias = dbToLinear((currentOffsets[2] + currentOffsets[3]) * 0.5f)
        val vocDeBias = dbToLinear((currentOffsets[4] + currentOffsets[5] + currentOffsets[6]) / 3f)
        val presDeBias = dbToLinear(currentOffsets[7])
        val airDeBias = dbToLinear((currentOffsets[8] + currentOffsets[9]) * 0.5f)

        val pSub = sqrt((avgRange(weightedBins, 0, 5) / subDeBias).coerceAtLeast(0f)) * 0.86f
        val pMid = sqrt((avgRange(weightedBins, 6, 10) / midDeBias).coerceAtLeast(0f)) * 0.96f
        val pVoc = sqrt((avgRange(weightedBins, 11, 21) / vocDeBias).coerceAtLeast(0f)) * 1.12f
        val pPres = sqrt((avgRange(weightedBins, 22, 26) / presDeBias).coerceAtLeast(0f)) * 1.08f
        val pAir = sqrt((avgRange(weightedBins, 27, 31) / airDeBias).coerceAtLeast(0f)) * 1.04f

        val sum = pSub + pMid + pVoc + pPres + pAir
        if (sum < 0.05f) return null

        val rSub = pSub / sum
        val rMid = pMid / sum
        val rVoc = pVoc / sum
        val rPres = pPres / sum
        val rAir = pAir / sum
        val rms = max(frame.overallRms, rawPeak * 0.5f).coerceIn(0f, 1f)

        if (!initialized) {
            emaSub = rSub
            emaMid = rMid
            emaVoc = rVoc
            emaPres = rPres
            emaAir = rAir
            emaRms = rms
            fastSub = rSub
            emaPunch = 0.02f
            initialized = true
        } else {
            fastSub += 0.50f * (rSub - fastSub)
            val instPunch = abs(fastSub - emaSub)
            emaPunch += 0.25f * (instPunch - emaPunch)

            val alpha = 0.28f
            emaSub += alpha * (rSub - emaSub)
            emaMid += alpha * (rMid - emaMid)
            emaVoc += alpha * (rVoc - emaVoc)
            emaPres += alpha * (rPres - emaPres)
            emaAir += alpha * (rAir - emaAir)
            emaRms += alpha * (rms - emaRms)
        }

        // Compute subtle, musical Studio-Baseline dynamic balancing offsets (10 ISO bands: 31..16k Hz)
        targetOffsets.fill(0f)

        val vocalStrength = if (emaVoc > 0.23f && emaVoc > emaSub * 1.08f) {
            ((emaVoc - 0.23f) / 0.16f).coerceIn(0f, 1f)
        } else 0f

        val bassDropStrength = max(
            ((emaSub - 0.22f) / 0.16f).coerceIn(0f, 1f),
            ((emaPunch - 0.035f) / 0.075f).coerceIn(0f, 1f)
        )

        val harshStrength = if (emaPres > 0.24f && emaRms > 0.34f) {
            ((emaPres - 0.24f) / 0.14f).coerceIn(0f, 1f)
        } else 0f

        val quietStrength = if (emaRms in 0.04f..0.24f) {
            ((0.24f - emaRms) / 0.20f).coerceIn(0f, 1f)
        } else 0f

        // 1. Vocal Clarity during vocal-heavy sections (clean 250Hz mud, lift 1k-4k presence)
        if (vocalStrength > 0.05f) {
            targetOffsets[2] -= 0.45f * vocalStrength // 125 Hz
            targetOffsets[3] -= 0.95f * vocalStrength // 250 Hz
            targetOffsets[5] += 0.70f * vocalStrength // 1 kHz
            targetOffsets[6] += 1.55f * vocalStrength // 2 kHz
            targetOffsets[7] += 1.20f * vocalStrength // 4 kHz
        }

        // 2. Tight Bass Control during drops (clean sub foundation + tighten boomy 125-250 Hz)
        if (bassDropStrength > 0.05f) {
            targetOffsets[0] += 0.85f * bassDropStrength // 31 Hz
            targetOffsets[1] += 1.35f * bassDropStrength // 62 Hz
            targetOffsets[2] -= 0.55f * bassDropStrength // 125 Hz
            targetOffsets[3] -= 1.05f * bassDropStrength // 250 Hz
            targetOffsets[6] += 0.45f * bassDropStrength // 2 kHz vocal cut-through
        }

        // 3. Gentle Sibilance / Harshness Taming on bright, loud mixes
        if (harshStrength > 0.05f) {
            targetOffsets[7] -= 0.95f * harshStrength // 4 kHz
            targetOffsets[8] -= 0.85f * harshStrength // 8 kHz
            targetOffsets[9] += 0.25f * harshStrength // 16 kHz silky air
        }

        // 4. Low-Volume Fletcher-Munson Detail Contour on soft acoustic/quiet passages
        if (quietStrength > 0.05f) {
            targetOffsets[1] += 0.85f * quietStrength // 62 Hz warmth
            targetOffsets[8] += 0.55f * quietStrength // 8 kHz sparkle
            targetOffsets[9] += 0.75f * quietStrength // 16 kHz air
        }

        for (i in 0 until 10) {
            targetOffsets[i] = targetOffsets[i].coerceIn(-2.2f, 2.6f)
        }

        currentLabel = when {
            vocalStrength >= bassDropStrength && vocalStrength > 0.28f -> "Studio • Vocal Clarity"
            bassDropStrength > 0.28f -> "Studio • Tight Bass Drop"
            harshStrength > 0.30f -> "Studio • Smooth Highs"
            quietStrength > 0.35f -> "Studio • Quiet Detail"
            else -> "Studio • Reference Balance"
        }

        return interpolateAndCommit()
    }

    private fun interpolateAndCommit(): AdaptiveEqFrameResult {
        var maxCommitDelta = 0f
        for (i in 0 until 10) {
            val cur = currentOffsets[i]
            val tgt = targetOffsets[i]
            // Asymmetric attack/release damping + max slew clamp (0.32 dB per 200ms) for click-free transitions
            val alpha = if (abs(tgt) > abs(cur)) 0.24f else 0.11f
            val step = ((tgt - cur) * alpha).coerceIn(-0.32f, 0.32f)
            val next = (cur + step).coerceIn(-2.2f, 2.6f)
            currentOffsets[i] = if (abs(next) < 0.03f && abs(tgt) < 0.03f) 0f else next
            maxCommitDelta = max(maxCommitDelta, abs(currentOffsets[i] - lastCommittedOffsets[i]))
        }

        val shouldCommit = maxCommitDelta >= 0.08f
        if (shouldCommit) {
            currentOffsets.copyInto(lastCommittedOffsets)
        }
        return AdaptiveEqFrameResult(
            bandOffsetsDb = currentOffsets.copyOf(),
            modeLabel = currentLabel,
            shouldCommitToDsp = shouldCommit
        )
    }

    private fun dbToLinear(db: Float): Float {
        return 10.0.pow((db.coerceIn(-6f, 6f) / 20.0)).toFloat().coerceAtLeast(0.5f)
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
