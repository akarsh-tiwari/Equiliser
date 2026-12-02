package com.equiliser.dsp.audio

import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.model.EqBandConfig
import com.equiliser.dsp.model.EqStageMode
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.ln
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Precision RBJ Audio-EQ-Cookbook biquad transfer-function evaluator for:
 * 1. 10-band Parametric Peaking EQ (center frequency, gain dB, Q-factor 0.5..4.0)
 * 2. Sub-Bass Low-Shelf Filter (< 90 Hz clean sub-bass boost)
 * 3. Log-spaced DynamicsProcessing Pre-EQ (32-band) & Post-EQ (64-band) synthesis
 * 4. Anti-clipping Auto-Preamp peak ceiling calculation
 */
object BiquadMath {

    private const val SAMPLE_RATE = 48000.0
    private const val SUB_BASS_SHELF_FREQ_HZ = 85.0
    private const val SUB_BASS_SHELF_SLOPE = 0.85
    private const val MAX_BASS_SHELF_DB = 7.5

    private data class BiquadCoeffs(
        val b0: Double,
        val b1: Double,
        val b2: Double,
        val a0: Double,
        val a1: Double,
        val a2: Double
    ) {
        fun magnitudeDbAt(freqHz: Double): Double {
            val w = 2.0 * PI * freqHz.coerceIn(10.0, SAMPLE_RATE * 0.49) / SAMPLE_RATE
            val cosW = cos(w)
            val sinW = sin(w)
            val cos2W = cos(2.0 * w)
            val sin2W = sin(2.0 * w)

            val numRe = b0 + b1 * cosW + b2 * cos2W
            val numIm = -(b1 * sinW + b2 * sin2W)
            val denRe = a0 + a1 * cosW + a2 * cos2W
            val denIm = -(a1 * sinW + a2 * sin2W)

            val denSq = (denRe * denRe + denIm * denIm).coerceAtLeast(1e-18)
            val magSq = ((numRe * numRe + numIm * numIm) / denSq).coerceAtLeast(1e-18)
            return 10.0 * log10(magSq)
        }
    }

    private fun peakingCoeffs(freqHz: Double, gainDb: Double, qFactor: Double): BiquadCoeffs? {
        if (abs(gainDb) < 0.01) return null
        val a = 10.0.pow(gainDb / 40.0)
        val w0 = 2.0 * PI * freqHz.coerceIn(20.0, 20000.0) / SAMPLE_RATE
        val q = qFactor.coerceIn(0.5, 4.0)
        val alpha = sin(w0) / (2.0 * q)

        return BiquadCoeffs(
            b0 = 1.0 + alpha * a,
            b1 = -2.0 * cos(w0),
            b2 = 1.0 - alpha * a,
            a0 = 1.0 + alpha / a,
            a1 = -2.0 * cos(w0),
            a2 = 1.0 - alpha / a
        )
    }

    private fun lowShelfCoeffs(freqHz: Double, gainDb: Double, slope: Double): BiquadCoeffs? {
        if (abs(gainDb) < 0.01) return null
        val a = 10.0.pow(gainDb / 40.0)
        val w0 = 2.0 * PI * freqHz / SAMPLE_RATE
        val cosW0 = cos(w0)
        val sinW0 = sin(w0)
        val alpha = (sinW0 / 2.0) * sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
        val twoSqrtAAlpha = 2.0 * sqrt(a) * alpha

        return BiquadCoeffs(
            b0 = a * ((a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha),
            b1 = 2.0 * a * ((a - 1.0) - (a + 1.0) * cosW0),
            b2 = a * ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha),
            a0 = (a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha,
            a1 = -2.0 * ((a - 1.0) + (a + 1.0) * cosW0),
            a2 = (a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha
        )
    }

    /**
     * Generates log-spaced frequency points between [minHz] and [maxHz].
     */
    fun logSpacedFrequencies(count: Int, minHz: Float = 20f, maxHz: Float = 20000f): FloatArray {
        if (count <= 1) return floatArrayOf(maxHz)
        val lnMin = ln(minHz.toDouble())
        val lnMax = ln(maxHz.toDouble())
        return FloatArray(count) { idx ->
            val t = idx.toDouble() / (count - 1).toDouble()
            kotlin.math.exp(lnMin + t * (lnMax - lnMin)).toFloat()
        }
    }

    /**
     * Generates upper cutoff frequencies for DynamicsProcessing EqBands so each band center
     * sits geometrically in the middle of its passband, ending at 20,000 Hz.
     */
    fun dynamicsCutoffFrequencies(bandCount: Int): Pair<FloatArray, FloatArray> {
        val lnMin = ln(22.0)
        val lnMax = ln(20000.0)
        val centers = FloatArray(bandCount)
        val cutoffs = FloatArray(bandCount)
        val step = (lnMax - lnMin) / bandCount.toDouble()
        for (i in 0 until bandCount) {
            val centerLn = lnMin + (i + 0.5) * step
            val upperCutoffLn = lnMin + (i + 1.0) * step
            centers[i] = kotlin.math.exp(centerLn).toFloat()
            cutoffs[i] = if (i == bandCount - 1) 20000f else kotlin.math.exp(upperCutoffLn).toFloat()
        }
        return centers to cutoffs
    }

    /**
     * Evaluates composite EQ + Sub-Bass Low-Shelf magnitude response (in dB) across [sampleFrequencies].
     */
    fun evaluateCompositeResponse(
        sampleFrequencies: FloatArray,
        bands: List<EqBandConfig>,
        bassBoostPercent: Float
    ): FloatArray {
        val activeFilters = ArrayList<BiquadCoeffs>(bands.size + 1)
        for (band in bands) {
            if (!band.enabled) continue
            peakingCoeffs(
                freqHz = band.frequencyHz.toDouble(),
                gainDb = band.gainDb.toDouble(),
                qFactor = band.qFactor.toDouble()
            )?.let { activeFilters.add(it) }
        }
        val shelfGainDb = (bassBoostPercent.coerceIn(0f, 100f) / 100.0) * MAX_BASS_SHELF_DB
        lowShelfCoeffs(SUB_BASS_SHELF_FREQ_HZ, shelfGainDb, SUB_BASS_SHELF_SLOPE)?.let {
            activeFilters.add(it)
        }

        if (activeFilters.isEmpty()) {
            return FloatArray(sampleFrequencies.size) { 0f }
        }

        return FloatArray(sampleFrequencies.size) { idx ->
            val f = sampleFrequencies[idx].toDouble()
            var sumDb = 0.0
            for (filter in activeFilters) {
                sumDb += filter.magnitudeDbAt(f)
            }
            sumDb.toFloat().coerceIn(-24f, 24f)
        }
    }

    /**
     * Evaluates ONLY the 10-band parametric EQ response (without sub-bass shelf).
     */
    private fun evaluateParametricOnly(
        sampleFrequencies: FloatArray,
        bands: List<EqBandConfig>
    ): FloatArray {
        val activeFilters = ArrayList<BiquadCoeffs>(bands.size)
        for (band in bands) {
            if (!band.enabled) continue
            peakingCoeffs(
                freqHz = band.frequencyHz.toDouble(),
                gainDb = band.gainDb.toDouble(),
                qFactor = band.qFactor.toDouble()
            )?.let { activeFilters.add(it) }
        }
        if (activeFilters.isEmpty()) return FloatArray(sampleFrequencies.size) { 0f }

        return FloatArray(sampleFrequencies.size) { idx ->
            val f = sampleFrequencies[idx].toDouble()
            var sumDb = 0.0
            for (filter in activeFilters) {
                sumDb += filter.magnitudeDbAt(f)
            }
            sumDb.toFloat().coerceIn(-24f, 24f)
        }
    }

    private fun evaluateBassShelfOnly(
        sampleFrequencies: FloatArray,
        bassBoostPercent: Float
    ): FloatArray {
        val shelfGainDb = (bassBoostPercent.coerceIn(0f, 100f) / 100.0) * MAX_BASS_SHELF_DB
        val filter = lowShelfCoeffs(SUB_BASS_SHELF_FREQ_HZ, shelfGainDb, SUB_BASS_SHELF_SLOPE)
            ?: return FloatArray(sampleFrequencies.size) { 0f }
        return FloatArray(sampleFrequencies.size) { idx ->
            filter.magnitudeDbAt(sampleFrequencies[idx].toDouble()).toFloat()
        }
    }

    /**
     * Synthesizes exact per-band gains for DynamicsProcessing Pre-EQ (32 bands) and Post-EQ (64 bands).
     */
    fun synthesizeStageGains(
        preCenters: FloatArray,
        postCenters: FloatArray,
        bands: List<EqBandConfig>,
        bassBoostPercent: Float,
        stageMode: EqStageMode
    ): Pair<FloatArray, FloatArray> {
        val preShelf = evaluateBassShelfOnly(preCenters, bassBoostPercent)
        return when (stageMode) {
            EqStageMode.POST_EQ_ONLY -> {
                val postParametric = evaluateParametricOnly(postCenters, bands)
                preShelf to postParametric
            }
            EqStageMode.PRE_EQ_ONLY -> {
                val preParametric = evaluateParametricOnly(preCenters, bands)
                val combinedPre = FloatArray(preCenters.size) { i ->
                    (preShelf[i] + preParametric[i]).coerceIn(-24f, 24f)
                }
                combinedPre to FloatArray(postCenters.size) { 0f }
            }
            EqStageMode.DUAL_PRE_POST -> {
                val preParametric = evaluateParametricOnly(preCenters, bands)
                val postParametric = evaluateParametricOnly(postCenters, bands)
                val preOut = FloatArray(preCenters.size) { i ->
                    (preShelf[i] + preParametric[i] * 0.35f).coerceIn(-24f, 24f)
                }
                val postOut = FloatArray(postCenters.size) { i ->
                    (postParametric[i] * 0.65f).coerceIn(-24f, 24f)
                }
                preOut to postOut
            }
        }
    }

    private val peakScanGrid: FloatArray by lazy {
        logSpacedFrequencies(count = 160, minHz = 20f, maxHz = 20000f)
    }

    /**
     * Finds the maximum positive gain (in dB) across 20 Hz - 20 kHz so Auto-Preamp can lower
     * input gain by that exact ceiling and eliminate digital inter-band clipping.
     */
    fun maxPositivePeakDb(bands: List<EqBandConfig>, bassBoostPercent: Float): Float {
        val response = evaluateCompositeResponse(peakScanGrid, bands, bassBoostPercent)
        var maxBoost = 0f
        for (v in response) {
            maxBoost = max(maxBoost, v)
        }
        // Also ensure individual band slider boost is accounted for as a lower bound
        for (b in bands) {
            if (b.enabled) maxBoost = max(maxBoost, b.gainDb)
        }
        return maxBoost
    }

    fun effectivePreampDb(
        manualPreampDb: Float,
        autoPreamp: Boolean,
        bands: List<EqBandConfig>,
        bassBoostPercent: Float
    ): Float {
        val clampedManual = manualPreampDb.coerceIn(DspConstants.MIN_PREAMP_DB, DspConstants.MAX_PREAMP_DB)
        if (!autoPreamp) return clampedManual
        val autoCut = maxPositivePeakDb(bands, bassBoostPercent)
        return (clampedManual - autoCut - 0.2f).coerceIn(-24f, 15f)
    }
}
