package com.equiliser.dsp.preset

import com.equiliser.dsp.model.DspConstants
import com.equiliser.dsp.model.EqBandConfig
import com.equiliser.dsp.model.EqPreset
import com.equiliser.dsp.model.EqStageMode

object BuiltInPresets {

    const val CALL_VOICE_PRESET_ID = "call_voice_clarity"

    private fun bandsFrom(
        gains: FloatArray,
        qs: FloatArray = FloatArray(10) { DspConstants.DEFAULT_Q_FACTOR }
    ): List<EqBandConfig> {
        return DspConstants.ISO_FREQUENCIES.mapIndexed { idx, freq ->
            EqBandConfig(
                index = idx,
                frequencyHz = freq,
                gainDb = gains.getOrElse(idx) { 0f },
                qFactor = qs.getOrElse(idx) { DspConstants.DEFAULT_Q_FACTOR },
                enabled = true
            )
        }
    }

    private val LEGACY_ID_ALIASES = mapOf(
        "harman_target" to "harman_over_ear_2018",
        "autoeq_tws" to "harman_ie_tws",
        "clean_sub_bass" to "sub_bass_cannon_808",
        "crystal_vocals" to "podcast_clear_speech",
        "acoustic_soundstage" to "acoustic_ghazal_unplugged",
        "cinema_gaming" to "dolby_cinema_pro",
        "night_loudness" to "lofi_chill_fletcher"
    )

    // 10 ISO Bands: 31Hz, 62Hz, 125Hz, 250Hz, 500Hz, 1kHz, 2kHz, 4kHz, 8kHz, 16kHz
    val ALL: List<EqPreset> = listOf(
        // Harman Over-Ear 2018 Reference
        EqPreset(
            id = "harman_over_ear_2018",
            name = "Harman Over-Ear 2018 Reference",
            subtitle = "Gold-standard audiophile target: clean sub-bass shelf, zero 250 Hz mud, natural 2–4 kHz pinna gain & silky highs",
            category = "Audiophile",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(4.2f, 3.6f, 0.8f, -1.0f, 0.0f, 0.7f, 2.6f, 2.8f, 1.2f, 2.0f),
                qs = floatArrayOf(0.85f, 1.05f, 1.40f, 1.65f, 1.41f, 1.35f, 1.18f, 1.28f, 1.55f, 0.90f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 14f,
            virtualizerPercent = 12f,
            subBassPunchPercent = 18f,
            fidelityEnhancerPercent = 15f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Harman IE (In-Ear / TWS Master)
        EqPreset(
            id = "harman_ie_tws",
            name = "Harman IE (In-Ear / TWS Master)",
            subtitle = "Fixes bloated wireless mid-bass (-2.8 dB @ 125–250 Hz), fills hollow mids & tames 8 kHz sibilance",
            category = "Audiophile",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(2.8f, 1.0f, -2.6f, -2.8f, 0.4f, 1.8f, 3.2f, 2.9f, -1.8f, 1.6f),
                qs = floatArrayOf(0.95f, 1.25f, 1.30f, 1.40f, 1.41f, 1.30f, 1.20f, 1.35f, 2.30f, 1.05f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 10f,
            virtualizerPercent = 20f,
            subBassPunchPercent = 22f,
            fidelityEnhancerPercent = 20f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Crinacle IEF Neutral + Sub-Bass Boost
        EqPreset(
            id = "crinacle_ief_sub",
            name = "Crinacle IEF Neutral + Sub-Bass Boost",
            subtitle = "Dead-flat studio midrange with tactile sub-bass kick below 80 Hz and linear upper-harmonic extension",
            category = "Audiophile",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(5.0f, 3.8f, 0.4f, -0.4f, 0.0f, 0.2f, 1.6f, 1.8f, 0.4f, 1.2f),
                qs = floatArrayOf(0.82f, 1.05f, 1.60f, 1.75f, 1.41f, 1.41f, 1.30f, 1.40f, 1.65f, 1.00f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 24f,
            virtualizerPercent = 0f,
            subBassPunchPercent = 35f,
            fidelityEnhancerPercent = 12f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Sony WH-1000XM5 Warm Signature
        EqPreset(
            id = "sony_xm5_warm",
            name = "Sony WH-1000XM5 Warm Signature",
            subtitle = "Lush analog low-end warmth, full-bodied vocals & smooth fatigue-free treble roll-off",
            category = "Signature",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(4.0f, 4.4f, 2.6f, 1.0f, -0.4f, 0.6f, 1.8f, 1.2f, -0.8f, 0.6f),
                qs = floatArrayOf(0.90f, 1.00f, 1.20f, 1.35f, 1.41f, 1.35f, 1.25f, 1.40f, 1.60f, 1.00f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 22f,
            virtualizerPercent = 25f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 35f,
            binauralSurroundIntensityPercent = 42f,
            subBassPunchPercent = 28f,
            fidelityEnhancerPercent = 10f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Apple AirPods Pro 2 Adaptive Curve
        EqPreset(
            id = "airpods_pro_2_adaptive",
            name = "Apple AirPods Pro 2 Adaptive Curve",
            subtitle = "Balanced vocal-forward clarity, tight controlled punch & effortless top-octave air",
            category = "Signature",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(3.0f, 2.4f, 0.2f, -1.2f, 0.5f, 1.6f, 2.8f, 2.4f, 1.0f, 2.2f),
                qs = floatArrayOf(0.95f, 1.15f, 1.45f, 1.60f, 1.35f, 1.25f, 1.20f, 1.35f, 1.50f, 0.95f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 12f,
            virtualizerPercent = 24f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 30f,
            binauralSurroundIntensityPercent = 38f,
            subBassPunchPercent = 20f,
            fidelityEnhancerPercent = 28f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Sennheiser HD600 / HD800S Soundstage
        EqPreset(
            id = "sennheiser_hd600_800s",
            name = "Sennheiser HD600 / HD800S Soundstage",
            subtitle = "Reference open-back timbre, lifelike midrange intimacy & hyper-detailed holographic staging",
            category = "Audiophile",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(2.4f, 1.8f, 0.4f, 0.0f, 0.8f, 1.4f, 2.2f, 2.6f, 3.0f, 3.4f),
                qs = floatArrayOf(0.90f, 1.15f, 1.41f, 1.41f, 1.25f, 1.20f, 1.25f, 1.30f, 1.20f, 0.88f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 6f,
            virtualizerPercent = 55f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 62f,
            binauralSurroundIntensityPercent = 68f,
            subBassPunchPercent = 10f,
            fidelityEnhancerPercent = 34f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Dolby Atmos Cinema Pro (Replacement)
        EqPreset(
            id = "dolby_cinema_pro",
            name = "Dolby Atmos Cinema Pro (Replacement)",
            subtitle = "Expansive 3D surround virtualizer, crisp 1–4 kHz movie dialogue & theatrical LFE sub-bass rumble",
            category = "Cinema & Spatial",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(5.4f, 4.0f, -1.6f, -1.8f, 0.6f, 2.4f, 3.5f, 3.8f, 2.8f, 2.4f),
                qs = floatArrayOf(0.88f, 1.08f, 1.55f, 1.65f, 1.40f, 1.25f, 1.20f, 1.22f, 1.35f, 1.00f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 30f,
            virtualizerPercent = 68f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 72f,
            binauralSurroundIntensityPercent = 80f,
            subBassPunchPercent = 42f,
            fidelityEnhancerPercent = 32f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Pure Sub-Bass Cannon (Clean 808s)
        EqPreset(
            id = "sub_bass_cannon_808",
            name = "Pure Sub-Bass Cannon (Clean 808s)",
            subtitle = "Massive +7.5 dB @ 31 Hz & +5.5 dB @ 62 Hz with tight -2.5 dB @ 250 Hz anti-mud vocal cut",
            category = "Bass & Club",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(7.5f, 5.5f, 1.0f, -2.5f, -0.8f, 0.5f, 1.6f, 2.0f, 1.6f, 1.4f),
                qs = floatArrayOf(0.82f, 1.02f, 1.45f, 1.85f, 1.50f, 1.41f, 1.35f, 1.35f, 1.40f, 1.05f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 48f,
            virtualizerPercent = 18f,
            subBassPunchPercent = 68f,
            fidelityEnhancerPercent = 16f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Punchy Club & EDM Festival
        EqPreset(
            id = "punchy_club_edm",
            name = "Punchy Club & EDM Festival",
            subtitle = "Visceral 62 Hz chest slam, clean vocal drop, sparkling 8–16 kHz hi-hats & wide festival stereo",
            category = "Bass & Club",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(5.8f, 6.2f, 2.2f, -1.8f, -1.0f, 0.8f, 2.2f, 3.0f, 3.8f, 3.6f),
                qs = floatArrayOf(0.90f, 1.12f, 1.35f, 1.75f, 1.45f, 1.40f, 1.30f, 1.25f, 1.20f, 0.92f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 36f,
            virtualizerPercent = 45f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 58f,
            binauralSurroundIntensityPercent = 62f,
            subBassPunchPercent = 55f,
            fidelityEnhancerPercent = 38f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Bollywood & Hindi Vocals Master
        EqPreset(
            id = "bollywood_hindi_vocals",
            name = "Bollywood & Hindi Vocals Master",
            subtitle = "Silky lead vocals forward (1.5–3.5 kHz), punchy tabla/dholak transients & lush harmonium/strings",
            category = "Genre & Vocal",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(3.2f, 3.8f, 1.4f, -1.4f, 0.8f, 2.4f, 3.6f, 3.2f, 1.8f, 2.6f),
                qs = floatArrayOf(0.95f, 1.15f, 1.35f, 1.70f, 1.35f, 1.20f, 1.15f, 1.25f, 1.45f, 0.95f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 18f,
            virtualizerPercent = 30f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 38f,
            binauralSurroundIntensityPercent = 45f,
            subBassPunchPercent = 26f,
            fidelityEnhancerPercent = 32f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Acoustic, Ghazal & Unplugged
        EqPreset(
            id = "acoustic_ghazal_unplugged",
            name = "Acoustic, Ghazal & Unplugged",
            subtitle = "Intimate wood/tabla resonance, airy 8–16 kHz string shimmer & zero artificial bass bloat",
            category = "Genre & Vocal",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(1.2f, 2.0f, 1.4f, 0.4f, 0.8f, 1.6f, 2.4f, 2.6f, 3.6f, 3.8f),
                qs = floatArrayOf(1.00f, 1.15f, 1.30f, 1.41f, 1.35f, 1.25f, 1.25f, 1.25f, 1.12f, 0.88f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 6f,
            virtualizerPercent = 38f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 48f,
            binauralSurroundIntensityPercent = 50f,
            subBassPunchPercent = 8f,
            fidelityEnhancerPercent = 40f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Lo-Fi Chill & Late Night (Fletcher-Munson)
        EqPreset(
            id = "lofi_chill_fletcher",
            name = "Lo-Fi Chill & Late Night (Fletcher-Munson)",
            subtitle = "Cozy equal-loudness low-volume warmth with plush sub-bass & soft rolled-off upper treble",
            category = "Cinema & Spatial",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(4.8f, 3.8f, 2.0f, 0.4f, -0.8f, -1.4f, -1.0f, -0.4f, 1.4f, 1.8f),
                qs = floatArrayOf(0.88f, 1.05f, 1.25f, 1.40f, 1.40f, 1.30f, 1.35f, 1.45f, 1.30f, 1.00f)
            ),
            preampDb = -1.0f,
            autoPreamp = true,
            bassBoostPercent = 20f,
            virtualizerPercent = 22f,
            subBassPunchPercent = 24f,
            nightModeEnabled = true,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Podcast & Clear Speech
        EqPreset(
            id = "podcast_clear_speech",
            name = "Podcast & Clear Speech",
            subtitle = "Cuts 31–125 Hz AC/traffic rumble and elevates 2–4 kHz consonant intelligibility",
            category = "Genre & Vocal",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(-6.5f, -4.5f, -2.2f, -0.8f, 1.4f, 3.4f, 4.2f, 3.8f, 0.8f, -0.6f),
                qs = floatArrayOf(0.85f, 1.05f, 1.35f, 1.55f, 1.35f, 1.20f, 1.15f, 1.25f, 1.80f, 1.20f)
            ),
            preampDb = 0.5f,
            autoPreamp = true,
            bassBoostPercent = 0f,
            virtualizerPercent = 0f,
            fidelityEnhancerPercent = 25f,
            nightModeEnabled = true,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Competitive Gaming (Footsteps & Directional)
        EqPreset(
            id = "competitive_gaming_fps",
            name = "Competitive Gaming (Footsteps & Directional)",
            subtitle = "Tames booming 62–125 Hz explosions & sharpens 2–8 kHz footsteps, reloads & spatial cues",
            category = "Cinema & Spatial",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(-2.5f, -3.5f, -3.0f, -1.2f, 0.8f, 2.2f, 4.2f, 4.6f, 3.8f, 1.8f),
                qs = floatArrayOf(1.00f, 1.20f, 1.35f, 1.50f, 1.40f, 1.30f, 1.18f, 1.20f, 1.30f, 1.15f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 0f,
            virtualizerPercent = 65f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 52f,
            binauralSurroundIntensityPercent = 78f,
            fidelityEnhancerPercent = 45f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Rock & Metal Clarity
        EqPreset(
            id = "rock_metal_clarity",
            name = "Rock & Metal Clarity",
            subtitle = "Tightens fast double-kick drums, adds 1–4 kHz electric guitar crunch & controls cymbal glare",
            category = "Genre & Vocal",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(3.8f, 4.2f, 0.8f, -2.2f, -0.6f, 2.0f, 3.4f, 3.2f, 1.0f, 2.4f),
                qs = floatArrayOf(0.92f, 1.15f, 1.45f, 1.85f, 1.50f, 1.30f, 1.22f, 1.30f, 1.90f, 0.95f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 18f,
            virtualizerPercent = 26f,
            subBassPunchPercent = 34f,
            fidelityEnhancerPercent = 30f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Studio Flat Reference (0.0 dB)
        EqPreset(
            id = "studio_flat",
            name = "Studio Flat Reference (0.0 dB)",
            subtitle = "Pure uncolored 0.0 dB bit-accurate reference path with active -0.1 dBFS anti-clipping limiter",
            category = "Audiophile",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 0f,
            virtualizerPercent = 0f,
            limiterEnabled = true,
            stageMode = EqStageMode.POST_EQ_ONLY
        ),

        // Apple MacBook Air M4 (4-Speaker Studio Reference — Cross-Platform Sync)
        EqPreset(
            id = "m4_air_speakers_master",
            name = "MacBook Air M4 (4-Speaker Studio)",
            subtitle = "Calibrated for M4 Air 4-speaker array: controlled 62 Hz warmth, -1.8 dB @ 250 Hz desk-reflection cut & holographic vocal clarity",
            category = "Apple Silicon",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(1.4f, 3.8f, 1.2f, -1.8f, -0.8f, 0.8f, 2.4f, 2.6f, 1.8f, 2.6f),
                qs = floatArrayOf(1.10f, 1.05f, 1.35f, 1.75f, 1.50f, 1.30f, 1.20f, 1.28f, 1.45f, 0.92f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 14f,
            virtualizerPercent = 32f,
            binaural3dEnabled = true,
            binauralRoomSizePercent = 40f,
            binauralSurroundIntensityPercent = 48f,
            subBassPunchPercent = 24f,
            fidelityEnhancerPercent = 26f,
            limiterEnabled = true,
            stageMode = EqStageMode.DUAL_PRE_POST
        ),

        // Call Clarity & Voice Boost (Automatic during Cellular / VoIP calls)
        EqPreset(
            id = "call_voice_clarity",
            name = "Call Clarity & Voice Boost",
            subtitle = "Low-latency call tuning: attenuates <150 Hz wind/rumble & lifts 1–4 kHz speech articulation",
            category = "Voice & Calls",
            isBuiltIn = true,
            bands = bandsFrom(
                gains = floatArrayOf(-8.5f, -6.5f, -3.5f, -1.2f, 1.0f, 3.2f, 4.6f, 4.2f, 1.0f, -2.0f),
                qs = floatArrayOf(0.85f, 1.05f, 1.35f, 1.55f, 1.35f, 1.18f, 1.15f, 1.25f, 1.65f, 1.10f)
            ),
            preampDb = 0.0f,
            autoPreamp = true,
            bassBoostPercent = 0f,
            virtualizerPercent = 0f,
            fidelityEnhancerPercent = 22f,
            nightModeEnabled = true,
            limiterEnabled = true,
            stageMode = EqStageMode.PRE_EQ_ONLY
        )
    )

    fun resolveCanonicalId(id: String): String = LEGACY_ID_ALIASES[id] ?: id

    fun findById(id: String): EqPreset? {
        val canonical = resolveCanonicalId(id)
        return ALL.firstOrNull { it.id == canonical }
    }
}
