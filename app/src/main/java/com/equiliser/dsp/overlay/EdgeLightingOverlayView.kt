package com.equiliser.dsp.overlay

import android.content.Context
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.SweepGradient
import android.os.Build
import android.view.RoundedCorner
import android.view.View
import com.equiliser.dsp.model.AppBackgroundTheme
import com.equiliser.dsp.model.EdgeColorTheme
import com.equiliser.dsp.model.EdgeTriggerMode
import com.equiliser.dsp.model.PersistedDspConfig
import com.equiliser.dsp.model.VisualizerFrame
import com.equiliser.dsp.ui.theme.resolveEdgeSweepColorsForTheme
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.sin

/**
 * Hardware-rendered reactive 4-sided screen perimeter lighting overlay.
 * Automatically adapts to display corner curvature, camera punch-hole insets, multi-stop gradients,
 * and split Bass vs. Vocal color assignments while hiding (`View.GONE`) during audio silence.
 */
class EdgeLightingOverlayView(context: Context) : View(context) {

    private val density = resources.displayMetrics.density

    private val corePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    private val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    private val cornerBloomPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }

    private val shimmerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }

    private val borderRect = RectF()
    private val shaderMatrix = Matrix()

    private var cachedTheme: EdgeColorTheme? = null
    private var cachedBgTheme: AppBackgroundTheme? = null
    private var cachedThemeAccent: Long = 0L
    private var cachedCustomColor: Long = 0L
    private var cachedStop2: Long = 0L
    private var cachedStop3: Long = 0L
    private var cachedThreeStops: Boolean = true
    private var cachedBassArgb: Long = 0L
    private var cachedVocalArgb: Long = 0L
    private var cachedWidth: Int = 0
    private var cachedHeight: Int = 0
    private var cachedBlurPx: Float = -1f
    private var sweepShader: SweepGradient? = null

    private var config: PersistedDspConfig = PersistedDspConfig()
    private var latestFrame: VisualizerFrame = VisualizerFrame()
    private var masterFadeAlpha: Float = 0f

    fun updateState(newConfig: PersistedDspConfig, frame: VisualizerFrame) {
        config = newConfig
        latestFrame = frame

        val targetAlpha = if (newConfig.edgeLightingEnabled && frame.isAudioActive) 1f else 0f
        masterFadeAlpha += (targetAlpha - masterFadeAlpha) * (if (targetAlpha > masterFadeAlpha) 0.35f else 0.14f)

        if (masterFadeAlpha <= 0.01f && !frame.isAudioActive) {
            masterFadeAlpha = 0f
            if (visibility != GONE) {
                visibility = GONE
            }
            return
        }

        if (visibility != VISIBLE) {
            visibility = VISIBLE
        }
        postInvalidateOnAnimation()
    }

    private fun resolveCornerRadiusPx(cfg: PersistedDspConfig): Float {
        if (cfg.edgeCornerRadiusDp > 0.5f) {
            return cfg.edgeCornerRadiusDp.coerceIn(4f, 48f) * density
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val insets = rootWindowInsets
            val topLeft = insets?.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT)?.radius
            if (topLeft != null && topLeft > 0) {
                return topLeft.toFloat()
            }
        }
        return 26f * density
    }

    private fun ensureShader(w: Int, h: Int, cfg: PersistedDspConfig) {
        val theme = cfg.edgeColorTheme
        if (w <= 0 || h <= 0) return
        if (sweepShader != null &&
            cachedWidth == w &&
            cachedHeight == h &&
            cachedTheme == theme &&
            cachedBgTheme == cfg.backgroundTheme &&
            cachedThemeAccent == cfg.customThemeAccentArgb &&
            cachedCustomColor == cfg.edgeCustomColorArgb &&
            cachedStop2 == cfg.edgeCustomStop2Argb &&
            cachedStop3 == cfg.edgeCustomStop3Argb &&
            cachedThreeStops == cfg.edgeUseThreeStops &&
            cachedBassArgb == cfg.edgeBassColorArgb &&
            cachedVocalArgb == cfg.edgeVocalColorArgb
        ) {
            return
        }
        cachedWidth = w
        cachedHeight = h
        cachedTheme = theme
        cachedBgTheme = cfg.backgroundTheme
        cachedThemeAccent = cfg.customThemeAccentArgb
        cachedCustomColor = cfg.edgeCustomColorArgb
        cachedStop2 = cfg.edgeCustomStop2Argb
        cachedStop3 = cfg.edgeCustomStop3Argb
        cachedThreeStops = cfg.edgeUseThreeStops
        cachedBassArgb = cfg.edgeBassColorArgb
        cachedVocalArgb = cfg.edgeVocalColorArgb

        val colors = when (theme) {
            EdgeColorTheme.ADAPTIVE_THEME -> resolveEdgeSweepColorsForTheme(cfg)
            EdgeColorTheme.CYBER_CYAN -> intArrayOf(
                0xFF00E5FF.toInt(),
                0xFF00E676.toInt(),
                0xFF00B8D4.toInt(),
                0xFF1DE9B6.toInt(),
                0xFF00E5FF.toInt()
            )
            EdgeColorTheme.RGB_SPECTRUM -> intArrayOf(
                0xFF00E5FF.toInt(),
                0xFF7C4DFF.toInt(),
                0xFFFF4081.toInt(),
                0xFFFFB300.toInt(),
                0xFF00E676.toInt(),
                0xFF00E5FF.toInt()
            )
            EdgeColorTheme.BASS_RED_GOLD -> intArrayOf(
                0xFFFF1744.toInt(),
                0xFFFF6D00.toInt(),
                0xFFFFD600.toInt(),
                0xFFFF3D00.toInt(),
                0xFFFF1744.toInt()
            )
            EdgeColorTheme.AMOLED_WHITE -> intArrayOf(
                0xFFFFFFFF.toInt(),
                0xFFB0BEC5.toInt(),
                0xFFE0F7FA.toInt(),
                0xFFB0BEC5.toInt(),
                0xFFFFFFFF.toInt()
            )
            EdgeColorTheme.CUSTOM -> {
                val c1 = cfg.edgeCustomColorArgb.toInt() or -0x1000000
                val c2 = cfg.edgeCustomStop2Argb.toInt() or -0x1000000
                if (cfg.edgeUseThreeStops) {
                    val c3 = cfg.edgeCustomStop3Argb.toInt() or -0x1000000
                    intArrayOf(c1, c2, c3, c1)
                } else {
                    intArrayOf(c1, c2, c1, c2, c1)
                }
            }
            EdgeColorTheme.SPLIT_BASS_VOCAL -> {
                val bassCol = cfg.edgeBassColorArgb.toInt() or -0x1000000
                val vocalCol = cfg.edgeVocalColorArgb.toInt() or -0x1000000
                intArrayOf(bassCol, vocalCol, bassCol, vocalCol, bassCol)
            }
        }

        sweepShader = SweepGradient(w / 2f, h / 2f, colors, null)
    }

    private fun updateBlurIfNeeded(blurPx: Float) {
        if (kotlin.math.abs(blurPx - cachedBlurPx) < 0.4f) return
        cachedBlurPx = blurPx
        glowPaint.maskFilter = if (blurPx > 0.6f) {
            BlurMaskFilter(blurPx, BlurMaskFilter.Blur.NORMAL)
        } else {
            null
        }
        cornerBloomPaint.maskFilter = if (blurPx > 0.6f) {
            BlurMaskFilter(blurPx * 1.35f, BlurMaskFilter.Blur.NORMAL)
        } else {
            null
        }
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val w = width
        val h = height
        if (w <= 0 || h <= 0 || masterFadeAlpha <= 0.01f) return

        val cfg = config
        val frame = latestFrame
        val sens = cfg.edgePulseSensitivity.coerceIn(0.4f, 2.5f)

        val rawBass = (frame.subBassLevel * sens).coerceIn(0f, 1f)
        val rawVocal = (max(frame.vocalMidLevel, frame.highShimmerLevel * 0.85f) * sens).coerceIn(0f, 1f)

        val bassDrive: Float
        val vocalDrive: Float
        when (cfg.edgeTriggerMode) {
            EdgeTriggerMode.BASS_ONLY -> {
                bassDrive = rawBass
                vocalDrive = 0f
            }
            EdgeTriggerMode.VOCALS_ONLY -> {
                bassDrive = rawVocal * 0.35f
                vocalDrive = rawVocal
            }
            EdgeTriggerMode.FULL_SPECTRUM -> {
                bassDrive = rawBass
                vocalDrive = rawVocal
            }
        }

        val combinedEnergy = max(bassDrive, vocalDrive).coerceIn(0f, 1f)
        val dynamicOpacity = (
            cfg.edgeOpacity.coerceIn(0.15f, 1.0f) *
                masterFadeAlpha *
                (0.32f + 0.68f * combinedEnergy)
            ).coerceIn(0f, 1f)

        if (dynamicOpacity <= 0.01f) return

        val baseThicknessPx = cfg.edgeThicknessDp.coerceIn(1.0f, 8.0f) * density
        val activeStrokePx = baseThicknessPx * (1.0f + bassDrive * 1.35f)
        val blurPx = cfg.edgeGlowBlurDp.coerceIn(0f, 28f) * density * (0.75f + bassDrive * 0.65f)

        ensureShader(w, h, cfg)
        updateBlurIfNeeded(blurPx)

        val shader = sweepShader ?: return
        val degrees = ((frame.phaseRad * 180f / PI.toFloat()) + vocalDrive * 48f) % 360f
        shaderMatrix.reset()
        shaderMatrix.postRotate(degrees, w / 2f, h / 2f)
        shader.setLocalMatrix(shaderMatrix)

        val inset = activeStrokePx * 0.55f + 1f
        borderRect.set(inset, inset, w - inset, h - inset)
        val cornerRad = (resolveCornerRadiusPx(cfg) - inset).coerceAtLeast(6f * density)

        val isSplitMode = cfg.edgeColorTheme == EdgeColorTheme.SPLIT_BASS_VOCAL
        val bassSolid = cfg.edgeBassColorArgb.toInt() or -0x1000000
        val vocalSolid = cfg.edgeVocalColorArgb.toInt() or -0x1000000

        // 1. Outer Neon Halo (Bass-dedicated in Split mode)
        if (blurPx > 0.6f) {
            if (isSplitMode) {
                glowPaint.shader = null
                glowPaint.color = bassSolid
            } else {
                glowPaint.shader = shader
            }
            glowPaint.strokeWidth = activeStrokePx * (2.1f + bassDrive * 1.4f)
            glowPaint.alpha = (dynamicOpacity * (145 + (bassDrive * 95).toInt())).toInt().coerceIn(0, 255)
            canvas.drawRoundRect(borderRect, cornerRad, cornerRad, glowPaint)
        }

        // 2. Crisp Core Perimeter Line (Vocal-accented in Split mode)
        if (isSplitMode) {
            corePaint.shader = null
            corePaint.color = vocalSolid
        } else {
            corePaint.shader = shader
        }
        corePaint.strokeWidth = activeStrokePx
        corePaint.alpha = (dynamicOpacity * 255f).toInt().coerceIn(0, 255)
        canvas.drawRoundRect(borderRect, cornerRad, cornerRad, corePaint)

        // 3. Sub-Bass 4-Corner & Cutout Impulse Ring (20-150 Hz)
        if (bassDrive > 0.22f) {
            val pulseAlpha = ((bassDrive - 0.22f) / 0.78f * dynamicOpacity * 225f).toInt().coerceIn(0, 255)
            if (isSplitMode) {
                cornerBloomPaint.shader = null
                cornerBloomPaint.color = bassSolid
            } else {
                cornerBloomPaint.shader = shader
            }
            cornerBloomPaint.strokeWidth = activeStrokePx * 2.4f
            cornerBloomPaint.alpha = pulseAlpha

            val arcBoxSize = cornerRad * 2.1f
            val tl = RectF(inset, inset, inset + arcBoxSize, inset + arcBoxSize)
            val tr = RectF(w - inset - arcBoxSize, inset, w - inset, inset + arcBoxSize)
            val br = RectF(w - inset - arcBoxSize, h - inset - arcBoxSize, w - inset, h - inset)
            val bl = RectF(inset, h - inset - arcBoxSize, inset + arcBoxSize, h - inset)
            canvas.drawArc(tl, 180f, 90f, false, cornerBloomPaint)
            canvas.drawArc(tr, 270f, 90f, false, cornerBloomPaint)
            canvas.drawArc(br, 0f, 90f, false, cornerBloomPaint)
            canvas.drawArc(bl, 90f, 90f, false, cornerBloomPaint)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val cutout = rootWindowInsets?.displayCutout?.boundingRects?.firstOrNull()
                if (cutout != null && cutout.width() in 10..(w / 3) && cutout.top < 120 * density) {
                    val cx = cutout.exactCenterX()
                    val cy = cutout.exactCenterY()
                    val r = (max(cutout.width(), cutout.height()) / 2f) + 3.5f * density + bassDrive * 3f * density
                    corePaint.strokeWidth = (baseThicknessPx * 0.85f).coerceAtLeast(1.5f * density)
                    corePaint.alpha = pulseAlpha
                    canvas.drawCircle(cx, cy, r, corePaint)
                }
            }
        }

        // 4. Vocal & Highs Side-Edge Shimmer Ripples (1-8 kHz)
        if (vocalDrive > 0.16f) {
            val rippleAlpha = ((vocalDrive - 0.16f) / 0.84f * dynamicOpacity * 235f).toInt().coerceIn(0, 255)
            shimmerPaint.color = if (isSplitMode) vocalSolid else Color.WHITE
            shimmerPaint.strokeWidth = (activeStrokePx * 0.72f).coerceAtLeast(1.4f * density)
            shimmerPaint.alpha = rippleAlpha

            val safeTop = cornerRad + 24f * density
            val safeBottom = (h - cornerRad - 24f * density).coerceAtLeast(safeTop + 40f)
            val span = safeBottom - safeTop
            val rippleLen = (span * (0.08f + vocalDrive * 0.16f)).coerceAtLeast(18f * density)

            for (rIdx in 0..1) {
                val wavePos = ((sin(frame.phaseRad * 1.8f + rIdx * PI.toFloat()) + 1f) * 0.5f)
                val centerY = safeTop + wavePos * span
                val yStart = (centerY - rippleLen / 2f).coerceAtLeast(safeTop)
                val yEnd = (centerY + rippleLen / 2f).coerceAtMost(safeBottom)
                canvas.drawLine(inset, yStart, inset, yEnd, shimmerPaint)
                canvas.drawLine(w - inset, h - yEnd, w - inset, h - yStart, shimmerPaint)
            }
        }
    }
}
