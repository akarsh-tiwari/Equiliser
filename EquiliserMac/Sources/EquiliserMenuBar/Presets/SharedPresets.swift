import Foundation

public enum SharedPresets {
    private static func makeBands(gains: [Double], qs: [Double]? = nil) -> [MenuBarBand] {
        let qVals = qs ?? Array(repeating: MenuBarDspConstants.defaultQ, count: 10)
        return MenuBarDspConstants.isoFrequencies.enumerated().map { idx, hz in
            MenuBarBand(index: idx, frequencyHz: hz, gainDb: gains[idx], qFactor: qVals[idx], enabled: true)
        }
    }

    public static let all: [MenuBarPreset] = [
        // 1. Harman Over-Ear 2018 Reference
        MenuBarPreset(
            id: "harman_over_ear_2018",
            name: "Harman Over-Ear 2018 Reference",
            subtitle: "Gold-standard audiophile target: clean sub-bass shelf, zero 250 Hz mud, natural 2–4 kHz pinna gain & silky highs",
            category: "Audiophile",
            isBuiltIn: true,
            bands: makeBands(gains: [4.2, 3.6, 0.8, -1.0, 0.0, 0.7, 2.6, 2.8, 1.2, 2.0], qs: [0.85, 1.05, 1.40, 1.65, 1.41, 1.35, 1.18, 1.28, 1.55, 0.90]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 12, virtualizerPercent: 0, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 2. Harman IE (In-Ear / TWS Master)
        MenuBarPreset(
            id: "harman_ie_tws",
            name: "Harman IE (In-Ear / TWS Master)",
            subtitle: "Fixes bloated wireless mid-bass (-2.8 dB @ 125–250 Hz), fills hollow mids & tames 8 kHz sibilance",
            category: "Audiophile",
            isBuiltIn: true,
            bands: makeBands(gains: [2.8, 1.0, -2.6, -2.8, 0.4, 1.8, 3.2, 2.9, -1.8, 1.6], qs: [0.95, 1.25, 1.30, 1.40, 1.41, 1.30, 1.20, 1.35, 2.30, 1.05]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 6, virtualizerPercent: 14, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 3. Crinacle IEF Neutral + Sub-Bass Boost
        MenuBarPreset(
            id: "crinacle_ief_sub",
            name: "Crinacle IEF Neutral + Sub-Bass Boost",
            subtitle: "Dead-flat studio midrange with tactile sub-bass kick below 80 Hz and linear upper-harmonic extension",
            category: "Audiophile",
            isBuiltIn: true,
            bands: makeBands(gains: [5.0, 3.8, 0.4, -0.4, 0.0, 0.2, 1.6, 1.8, 0.4, 1.2], qs: [0.82, 1.05, 1.60, 1.75, 1.41, 1.41, 1.30, 1.40, 1.65, 1.00]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 20, virtualizerPercent: 0, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 4. Sony WH-1000XM5 Warm Signature
        MenuBarPreset(
            id: "sony_xm5_warm",
            name: "Sony WH-1000XM5 Warm Signature",
            subtitle: "Lush analog low-end warmth, full-bodied vocals & smooth fatigue-free treble roll-off",
            category: "Signature",
            isBuiltIn: true,
            bands: makeBands(gains: [4.0, 4.4, 2.6, 1.0, -0.4, 0.6, 1.8, 1.2, -0.8, 0.6], qs: [0.90, 1.00, 1.20, 1.35, 1.41, 1.35, 1.25, 1.40, 1.60, 1.00]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 18, virtualizerPercent: 18, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 5. Apple AirPods Pro 2 Adaptive Curve
        MenuBarPreset(
            id: "airpods_pro_2_adaptive",
            name: "Apple AirPods Pro 2 Adaptive Curve",
            subtitle: "Balanced vocal-forward clarity, tight controlled punch & effortless top-octave air",
            category: "Signature",
            isBuiltIn: true,
            bands: makeBands(gains: [3.0, 2.4, 0.2, -1.2, 0.5, 1.6, 2.8, 2.4, 1.0, 2.2], qs: [0.95, 1.15, 1.45, 1.60, 1.35, 1.25, 1.20, 1.35, 1.50, 0.95]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 8, virtualizerPercent: 15, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 6. Sennheiser HD600 / HD800S Soundstage
        MenuBarPreset(
            id: "sennheiser_hd600_800s",
            name: "Sennheiser HD600 / HD800S Soundstage",
            subtitle: "Reference open-back timbre, lifelike midrange intimacy & hyper-detailed holographic staging",
            category: "Audiophile",
            isBuiltIn: true,
            bands: makeBands(gains: [2.4, 1.8, 0.4, 0.0, 0.8, 1.4, 2.2, 2.6, 3.0, 3.4], qs: [0.90, 1.15, 1.41, 1.41, 1.25, 1.20, 1.25, 1.30, 1.20, 0.88]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 5, virtualizerPercent: 38, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 7. Dolby Atmos Cinema Pro
        MenuBarPreset(
            id: "dolby_cinema_pro",
            name: "Dolby Atmos Cinema Pro (Spatial)",
            subtitle: "Expansive M/S surround stage, crisp 1–4 kHz dialogue & theatrical LFE sub-bass",
            category: "Cinema & Spatial",
            isBuiltIn: true,
            bands: makeBands(gains: [5.4, 4.0, -1.6, -1.8, 0.6, 2.4, 3.5, 3.8, 2.8, 2.4], qs: [0.88, 1.08, 1.55, 1.65, 1.40, 1.25, 1.20, 1.22, 1.35, 1.00]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 25, virtualizerPercent: 52, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 8. Pure Sub-Bass Cannon (Clean 808s)
        MenuBarPreset(
            id: "sub_bass_cannon_808",
            name: "Pure Sub-Bass Cannon (Clean 808s)",
            subtitle: "Massive +7.5 dB @ 31 Hz & +5.5 dB @ 62 Hz with tight -2.5 dB @ 250 Hz anti-mud cut",
            category: "Bass & Club",
            isBuiltIn: true,
            bands: makeBands(gains: [7.5, 5.5, 1.0, -2.5, -0.8, 0.5, 1.6, 2.0, 1.6, 1.4], qs: [0.82, 1.02, 1.45, 1.85, 1.50, 1.41, 1.35, 1.35, 1.40, 1.05]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 35, virtualizerPercent: 10, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 9. Punchy Club & EDM Festival
        MenuBarPreset(
            id: "punchy_club_edm",
            name: "Punchy Club & EDM Festival",
            subtitle: "Visceral 62 Hz chest slam, clean vocal drop, sparkling 8–16 kHz hi-hats & wide stereo",
            category: "Bass & Club",
            isBuiltIn: true,
            bands: makeBands(gains: [5.8, 6.2, 2.2, -1.8, -1.0, 0.8, 2.2, 3.0, 3.8, 3.6], qs: [0.90, 1.12, 1.35, 1.75, 1.45, 1.40, 1.30, 1.25, 1.20, 0.92]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 26, virtualizerPercent: 32, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 10. Bollywood & Hindi Vocals Master
        MenuBarPreset(
            id: "bollywood_hindi_vocals",
            name: "Bollywood & Hindi Vocals Master",
            subtitle: "Silky lead vocals forward (1.5–3.5 kHz), punchy tabla/dholak transients & lush strings",
            category: "Genre & Vocal",
            isBuiltIn: true,
            bands: makeBands(gains: [3.2, 3.8, 1.4, -1.4, 0.8, 2.4, 3.6, 3.2, 1.8, 2.6], qs: [0.95, 1.15, 1.35, 1.70, 1.35, 1.20, 1.15, 1.25, 1.45, 0.95]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 14, virtualizerPercent: 22, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 11. Acoustic, Ghazal & Unplugged
        MenuBarPreset(
            id: "acoustic_ghazal_unplugged",
            name: "Acoustic, Ghazal & Unplugged",
            subtitle: "Intimate wood/tabla resonance, airy 8–16 kHz string shimmer & zero artificial bass bloat",
            category: "Genre & Vocal",
            isBuiltIn: true,
            bands: makeBands(gains: [1.2, 2.0, 1.4, 0.4, 0.8, 1.6, 2.4, 2.6, 3.6, 3.8], qs: [1.00, 1.15, 1.30, 1.41, 1.35, 1.25, 1.25, 1.25, 1.12, 0.88]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 4, virtualizerPercent: 30, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 12. Lo-Fi Chill & Late Night (Fletcher-Munson)
        MenuBarPreset(
            id: "lofi_chill_fletcher",
            name: "Lo-Fi Chill & Late Night (Fletcher-Munson)",
            subtitle: "Cozy equal-loudness low-volume warmth with plush sub-bass & soft rolled-off treble",
            category: "Cinema & Spatial",
            isBuiltIn: true,
            bands: makeBands(gains: [4.8, 3.8, 2.0, 0.4, -0.8, -1.4, -1.0, -0.4, 1.4, 1.8], qs: [0.88, 1.05, 1.25, 1.40, 1.40, 1.30, 1.35, 1.45, 1.30, 1.00]),
            preampDb: -1.0, autoPreamp: true, bassBoostPercent: 16, virtualizerPercent: 16, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 13. Podcast & Clear Speech
        MenuBarPreset(
            id: "podcast_clear_speech",
            name: "Podcast & Clear Speech",
            subtitle: "Cuts 31–125 Hz AC/traffic rumble and elevates 2–4 kHz consonant intelligibility",
            category: "Genre & Vocal",
            isBuiltIn: true,
            bands: makeBands(gains: [-6.5, -4.5, -2.2, -0.8, 1.4, 3.4, 4.2, 3.8, 0.8, -0.6], qs: [0.85, 1.05, 1.35, 1.55, 1.35, 1.20, 1.15, 1.25, 1.80, 1.20]),
            preampDb: 0.5, autoPreamp: true, bassBoostPercent: 0, virtualizerPercent: 0, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 14. Competitive Gaming (Footsteps & Directional)
        MenuBarPreset(
            id: "competitive_gaming_fps",
            name: "Competitive Gaming (Footsteps & Directional)",
            subtitle: "Tames booming 62–125 Hz explosions & sharpens 2–8 kHz footsteps and spatial cues",
            category: "Cinema & Spatial",
            isBuiltIn: true,
            bands: makeBands(gains: [-2.5, -3.5, -3.0, -1.2, 0.8, 2.2, 4.2, 4.6, 3.8, 1.8], qs: [1.00, 1.20, 1.35, 1.50, 1.40, 1.30, 1.18, 1.20, 1.30, 1.15]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 0, virtualizerPercent: 48, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 15. Rock & Metal Clarity
        MenuBarPreset(
            id: "rock_metal_clarity",
            name: "Rock & Metal Clarity",
            subtitle: "Tightens fast double-kick drums, adds 1–4 kHz guitar crunch & controls cymbal glare",
            category: "Genre & Vocal",
            isBuiltIn: true,
            bands: makeBands(gains: [3.8, 4.2, 0.8, -2.2, -0.6, 2.0, 3.4, 3.2, 1.0, 2.4], qs: [0.92, 1.15, 1.45, 1.85, 1.50, 1.30, 1.22, 1.30, 1.90, 0.95]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 14, virtualizerPercent: 18, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 16. Studio Flat Reference (0.0 dB)
        MenuBarPreset(
            id: "studio_flat",
            name: "Studio Flat Reference (0.0 dB)",
            subtitle: "Pure uncolored 0.0 dB reference path with active -0.1 dBFS anti-clipping limiter",
            category: "Audiophile",
            isBuiltIn: true,
            bands: makeBands(gains: Array(repeating: 0.0, count: 10)),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 0, virtualizerPercent: 0, limiterEnabled: true, stageMode: "POST_EQ_ONLY"
        ),
        // 17. MacBook Air M4 (4-Speaker Studio)
        MenuBarPreset(
            id: "m4_air_speakers_master",
            name: "MacBook Air M4 (4-Speaker Studio)",
            subtitle: "Calibrated for M4 Air 4-speaker array: 62 Hz warmth, -1.8 dB @ 250 Hz cut & vocal clarity",
            category: "Apple Silicon",
            isBuiltIn: true,
            bands: makeBands(gains: [1.4, 3.8, 1.2, -1.8, -0.8, 0.8, 2.4, 2.6, 1.8, 2.6], qs: [1.10, 1.05, 1.35, 1.75, 1.50, 1.30, 1.20, 1.28, 1.45, 0.92]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 10, virtualizerPercent: 22, limiterEnabled: true, stageMode: "DUAL_PRE_POST"
        ),
        // 18. Call Clarity & Voice Boost
        MenuBarPreset(
            id: "call_voice_clarity",
            name: "Call Clarity & Voice Boost",
            subtitle: "Low-latency call tuning: attenuates <150 Hz wind/rumble & lifts 1–4 kHz speech clarity",
            category: "Voice & Calls",
            isBuiltIn: true,
            bands: makeBands(gains: [-8.5, -6.5, -3.5, -1.2, 1.0, 3.2, 4.6, 4.2, 1.0, -2.0], qs: [0.85, 1.05, 1.35, 1.55, 1.35, 1.18, 1.15, 1.25, 1.65, 1.10]),
            preampDb: 0.0, autoPreamp: true, bassBoostPercent: 0, virtualizerPercent: 0, limiterEnabled: true, stageMode: "PRE_EQ_ONLY"
        )
    ]

    public static func findById(_ id: String) -> MenuBarPreset? {
        all.first { $0.id == id }
    }
}
