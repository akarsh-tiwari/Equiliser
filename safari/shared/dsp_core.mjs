export const ISO_FREQUENCIES = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
export const ISO_SHORT_LABELS = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"];
export const ISO_FULL_LABELS = [
  "31 Hz", "62 Hz", "125 Hz", "250 Hz", "500 Hz",
  "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"
];

export const DEFAULT_Q = 1.41;

function makeBands(gains, qs = []) {
  return ISO_FREQUENCIES.map((frequencyHz, index) => ({
    index,
    frequencyHz,
    gainDb: Math.round(Math.max(-12, Math.min(12, gains[index] ?? 0)) * 10) / 10,
    qFactor: Math.round(Math.max(0.5, Math.min(4.0, qs[index] ?? DEFAULT_Q)) * 100) / 100,
    enabled: true
  }));
}

export const LEGACY_PRESET_ALIASES = {
  harman_target: "harman_over_ear_2018",
  autoeq_tws: "harman_ie_tws",
  clean_sub_bass: "sub_bass_cannon_808",
  crystal_vocals: "podcast_clear_speech",
  acoustic_soundstage: "acoustic_ghazal_unplugged",
  cinema_gaming: "dolby_cinema_pro",
  night_loudness: "lofi_chill_fletcher"
};

export const BUILT_IN_PRESETS = [
  {
    id: "m4_air_speakers_master",
    name: "MacBook Air M4 (4-Speaker Studio)",
    subtitle: "Calibrated for M4 Air 4-speaker array: controlled 62 Hz warmth, -1.8 dB @ 250 Hz desk-reflection cut & holographic vocal clarity",
    category: "Apple Silicon",
    isBuiltIn: true,
    bands: makeBands(
      [1.4, 3.8, 1.2, -1.8, -0.8, 0.8, 2.4, 2.6, 1.8, 2.6],
      [1.10, 1.05, 1.35, 1.75, 1.50, 1.30, 1.20, 1.28, 1.45, 0.92]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 10,
    virtualizerPercent: 22,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "harman_over_ear_2018",
    name: "Harman Over-Ear 2018 Reference",
    subtitle: "Gold-standard audiophile target for M4 3.5mm high-impedance jack: clean sub-bass shelf, zero 250 Hz mud & silky highs",
    category: "Audiophile",
    isBuiltIn: true,
    bands: makeBands(
      [4.2, 3.6, 0.8, -1.0, 0.0, 0.7, 2.6, 2.8, 1.2, 2.0],
      [0.85, 1.05, 1.40, 1.65, 1.41, 1.35, 1.18, 1.28, 1.55, 0.90]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 12,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "harman_ie_tws",
    name: "Harman IE (In-Ear / TWS Master)",
    subtitle: "Fixes bloated wireless mid-bass (-2.8 dB @ 125–250 Hz), fills hollow mids & tames 8 kHz sibilance",
    category: "Audiophile",
    isBuiltIn: true,
    bands: makeBands(
      [2.8, 1.0, -2.6, -2.8, 0.4, 1.8, 3.2, 2.9, -1.8, 1.6],
      [0.95, 1.25, 1.30, 1.40, 1.41, 1.30, 1.20, 1.35, 2.30, 1.05]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 6,
    virtualizerPercent: 14,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "crinacle_ief_sub",
    name: "Crinacle IEF Neutral + Sub-Bass Boost",
    subtitle: "Dead-flat studio midrange with tactile sub-bass kick below 80 Hz and linear upper-harmonic extension",
    category: "Audiophile",
    isBuiltIn: true,
    bands: makeBands(
      [5.0, 3.8, 0.4, -0.4, 0.0, 0.2, 1.6, 1.8, 0.4, 1.2],
      [0.82, 1.05, 1.60, 1.75, 1.41, 1.41, 1.30, 1.40, 1.65, 1.00]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 20,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "sony_xm5_warm",
    name: "Sony WH-1000XM5 Warm Signature",
    subtitle: "Lush analog low-end warmth, full-bodied vocals & smooth fatigue-free treble roll-off",
    category: "Signature",
    isBuiltIn: true,
    bands: makeBands(
      [4.0, 4.4, 2.6, 1.0, -0.4, 0.6, 1.8, 1.2, -0.8, 0.6],
      [0.90, 1.00, 1.20, 1.35, 1.41, 1.35, 1.25, 1.40, 1.60, 1.00]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 18,
    virtualizerPercent: 18,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "airpods_pro_2_adaptive",
    name: "Apple AirPods Pro 2 Adaptive Curve",
    subtitle: "Balanced vocal-forward clarity, tight controlled punch & effortless top-octave air on macOS Safari",
    category: "Signature",
    isBuiltIn: true,
    bands: makeBands(
      [3.0, 2.4, 0.2, -1.2, 0.5, 1.6, 2.8, 2.4, 1.0, 2.2],
      [0.95, 1.15, 1.45, 1.60, 1.35, 1.25, 1.20, 1.35, 1.50, 0.95]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 8,
    virtualizerPercent: 15,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "sennheiser_hd600_800s",
    name: "Sennheiser HD600 / HD800S Soundstage",
    subtitle: "Reference open-back timbre, lifelike midrange intimacy & hyper-detailed holographic staging",
    category: "Audiophile",
    isBuiltIn: true,
    bands: makeBands(
      [2.4, 1.8, 0.4, 0.0, 0.8, 1.4, 2.2, 2.6, 3.0, 3.4],
      [0.90, 1.15, 1.41, 1.41, 1.25, 1.20, 1.25, 1.30, 1.20, 0.88]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 5,
    virtualizerPercent: 38,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "dolby_cinema_pro",
    name: "Dolby Atmos Cinema Pro (Spatial)",
    subtitle: "Expansive M/S surround stage, crisp 1–4 kHz movie dialogue & theatrical LFE sub-bass rumble",
    category: "Cinema & Spatial",
    isBuiltIn: true,
    bands: makeBands(
      [5.4, 4.0, -1.6, -1.8, 0.6, 2.4, 3.5, 3.8, 2.8, 2.4],
      [0.88, 1.08, 1.55, 1.65, 1.40, 1.25, 1.20, 1.22, 1.35, 1.00]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 25,
    virtualizerPercent: 52,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "sub_bass_cannon_808",
    name: "Pure Sub-Bass Cannon (Clean 808s)",
    subtitle: "Massive +7.5 dB @ 31 Hz & +5.5 dB @ 62 Hz with tight -2.5 dB @ 250 Hz anti-mud vocal cut",
    category: "Bass & Club",
    isBuiltIn: true,
    bands: makeBands(
      [7.5, 5.5, 1.0, -2.5, -0.8, 0.5, 1.6, 2.0, 1.6, 1.4],
      [0.82, 1.02, 1.45, 1.85, 1.50, 1.41, 1.35, 1.35, 1.40, 1.05]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 35,
    virtualizerPercent: 10,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "punchy_club_edm",
    name: "Punchy Club & EDM Festival",
    subtitle: "Visceral 62 Hz chest slam, clean vocal drop, sparkling 8–16 kHz hi-hats & wide festival stereo",
    category: "Bass & Club",
    isBuiltIn: true,
    bands: makeBands(
      [5.8, 6.2, 2.2, -1.8, -1.0, 0.8, 2.2, 3.0, 3.8, 3.6],
      [0.90, 1.12, 1.35, 1.75, 1.45, 1.40, 1.30, 1.25, 1.20, 0.92]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 26,
    virtualizerPercent: 32,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "bollywood_hindi_vocals",
    name: "Bollywood & Hindi Vocals Master",
    subtitle: "Silky lead vocals forward (1.5–3.5 kHz), punchy tabla/dholak transients & lush harmonium/strings",
    category: "Genre & Vocal",
    isBuiltIn: true,
    bands: makeBands(
      [3.2, 3.8, 1.4, -1.4, 0.8, 2.4, 3.6, 3.2, 1.8, 2.6],
      [0.95, 1.15, 1.35, 1.70, 1.35, 1.20, 1.15, 1.25, 1.45, 0.95]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 14,
    virtualizerPercent: 22,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "acoustic_ghazal_unplugged",
    name: "Acoustic, Ghazal & Unplugged",
    subtitle: "Intimate wood/tabla resonance, airy 8–16 kHz string shimmer & zero artificial bass bloat",
    category: "Genre & Vocal",
    isBuiltIn: true,
    bands: makeBands(
      [1.2, 2.0, 1.4, 0.4, 0.8, 1.6, 2.4, 2.6, 3.6, 3.8],
      [1.00, 1.15, 1.30, 1.41, 1.35, 1.25, 1.25, 1.25, 1.12, 0.88]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 4,
    virtualizerPercent: 30,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "lofi_chill_fletcher",
    name: "Lo-Fi Chill & Late Night (Fletcher-Munson)",
    subtitle: "Cozy equal-loudness low-volume warmth with plush sub-bass & soft rolled-off upper treble",
    category: "Cinema & Spatial",
    isBuiltIn: true,
    bands: makeBands(
      [4.8, 3.8, 2.0, 0.4, -0.8, -1.4, -1.0, -0.4, 1.4, 1.8],
      [0.88, 1.05, 1.25, 1.40, 1.40, 1.30, 1.35, 1.45, 1.30, 1.00]
    ),
    preampDb: -1.0,
    autoPreamp: true,
    bassBoostPercent: 16,
    virtualizerPercent: 16,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "podcast_clear_speech",
    name: "Podcast & Clear Speech",
    subtitle: "Cuts 31–125 Hz AC/traffic rumble and elevates 2–4 kHz consonant intelligibility",
    category: "Genre & Vocal",
    isBuiltIn: true,
    bands: makeBands(
      [-6.5, -4.5, -2.2, -0.8, 1.4, 3.4, 4.2, 3.8, 0.8, -0.6],
      [0.85, 1.05, 1.35, 1.55, 1.35, 1.20, 1.15, 1.25, 1.80, 1.20]
    ),
    preampDb: 0.5,
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "competitive_gaming_fps",
    name: "Competitive Gaming (Footsteps & Directional)",
    subtitle: "Tames booming 62–125 Hz explosions & sharpens 2–8 kHz footsteps, reloads & spatial cues",
    category: "Cinema & Spatial",
    isBuiltIn: true,
    bands: makeBands(
      [-2.5, -3.5, -3.0, -1.2, 0.8, 2.2, 4.2, 4.6, 3.8, 1.8],
      [1.00, 1.20, 1.35, 1.50, 1.40, 1.30, 1.18, 1.20, 1.30, 1.15]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 48,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "rock_metal_clarity",
    name: "Rock & Metal Clarity",
    subtitle: "Tightens fast double-kick drums, adds 1–4 kHz electric guitar crunch & controls cymbal glare",
    category: "Genre & Vocal",
    isBuiltIn: true,
    bands: makeBands(
      [3.8, 4.2, 0.8, -2.2, -0.6, 2.0, 3.4, 3.2, 1.0, 2.4],
      [0.92, 1.15, 1.45, 1.85, 1.50, 1.30, 1.22, 1.30, 1.90, 0.95]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 14,
    virtualizerPercent: 18,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  },
  {
    id: "studio_flat",
    name: "Studio Flat Reference (0.0 dB)",
    subtitle: "Pure uncolored 0.0 dB bit-accurate reference path with active -0.1 dBFS anti-clipping limiter",
    category: "Audiophile",
    isBuiltIn: true,
    bands: makeBands([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  },
  {
    id: "call_voice_clarity",
    name: "Call Clarity & Voice Boost",
    subtitle: "Low-latency call tuning: attenuates <150 Hz wind/rumble & lifts 1–4 kHz speech articulation",
    category: "Voice & Calls",
    isBuiltIn: true,
    bands: makeBands(
      [-8.5, -6.5, -3.5, -1.2, 1.0, 3.2, 4.6, 4.2, 1.0, -2.0],
      [0.85, 1.05, 1.35, 1.55, 1.35, 1.18, 1.15, 1.25, 1.65, 1.10]
    ),
    preampDb: 0.0,
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "PRE_EQ_ONLY"
  }
];

export const BACKGROUND_THEMES = [
  { key: "AMOLED_PITCH_BLACK", title: "Pure AMOLED Pitch Black", accent: "#00e5ff", accent2: "#00e676", bgTop: "#000000", bgBottom: "#000000", bgGlass: "rgba(0, 0, 0, 0.96)", cardBg: "#0a0e14", border: "#1f2a38", textMain: "#f2f7fa", textDim: "#8ea0b2", isLight: false },
  { key: "FROSTED_TRANSLUCENT_GLASS", title: "Frosted Translucent Glass", accent: "#38d4ff", accent2: "#5ce6b0", bgTop: "#0c1524", bgBottom: "#132238", bgGlass: "rgba(16, 26, 42, 0.78)", cardBg: "rgba(255, 255, 255, 0.06)", border: "rgba(167, 211, 255, 0.24)", textMain: "#f4f8ff", textDim: "#9fb5ce", isLight: false },
  { key: "MIDNIGHT_CYBERPUNK_NEON", title: "Midnight Cyberpunk Neon", accent: "#ff2e93", accent2: "#00f0ff", bgTop: "#0b0518", bgBottom: "#1e0836", bgGlass: "rgba(18, 9, 38, 0.88)", cardBg: "rgba(33, 19, 60, 0.72)", border: "rgba(184, 77, 255, 0.38)", textMain: "#faf2ff", textDim: "#c2a8e8", isLight: false },
  { key: "WARM_STUDIO_AMBER", title: "Warm Studio Amber / Vinyl", accent: "#ffb300", accent2: "#ff6d3f", bgTop: "#120c06", bgBottom: "#1e130a", bgGlass: "rgba(26, 17, 10, 0.90)", cardBg: "rgba(40, 28, 17, 0.76)", border: "rgba(255, 179, 0, 0.28)", textMain: "#fff5e6", textDim: "#cbb293", isLight: false },
  { key: "MINIMALIST_LIGHT_SILVER", title: "Minimalist Light / Clean Silver", accent: "#0066e5", accent2: "#009968", bgTop: "#f2f5f9", bgBottom: "#e4ebf3", bgGlass: "rgba(245, 248, 252, 0.92)", cardBg: "rgba(255, 255, 255, 0.88)", border: "rgba(175, 193, 214, 0.72)", textMain: "#111b27", textDim: "#42546a", isLight: true },
  { key: "CUSTOM_GRADIENT", title: "Custom Gradient & Solid", accent: "#00e5ff", accent2: "#00e699", bgTop: "#0a101d", bgBottom: "#1a0b2e", bgGlass: "rgba(14, 18, 30, 0.88)", cardBg: "rgba(255, 255, 255, 0.06)", border: "rgba(0, 229, 255, 0.32)", textMain: "#f4f8fc", textDim: "#9fb5ce", isLight: false }
];

function argbNumToHex(argb, fallbackHex) {
  if (typeof argb !== "number" || Number.isNaN(argb)) return fallbackHex;
  const rgb = (argb >>> 0) & 0xffffff;
  return "#" + rgb.toString(16).padStart(6, "0");
}

function hexBrightness(hex) {
  const clean = String(hex || "#000000").replace("#", "");
  if (clean.length !== 6) return 0;
  const r = parseInt(clean.slice(0, 2), 16) / 255;
  const g = parseInt(clean.slice(2, 4), 16) / 255;
  const b = parseInt(clean.slice(4, 6), 16) / 255;
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function resolveThemePalette(config) {
  const key = config?.backgroundTheme || "FROSTED_TRANSLUCENT_GLASS";
  const found = BACKGROUND_THEMES.find((t) => t.key === key) || BACKGROUND_THEMES[1];
  if (found.key !== "CUSTOM_GRADIENT") return { ...found };

  const bgTop = argbNumToHex(config?.customBackgroundPrimaryArgb, "#0a101d");
  const bgBottom = config?.customBackgroundSolidOnly
    ? bgTop
    : argbNumToHex(config?.customBackgroundSecondaryArgb, "#1a0b2e");
  const accent = argbNumToHex(config?.customThemeAccentArgb, "#00e5ff");
  const light = hexBrightness(bgTop) > 0.52;
  return {
    key: "CUSTOM_GRADIENT",
    title: "Custom Gradient & Solid",
    accent,
    accent2: "#00e699",
    bgTop,
    bgBottom,
    bgGlass: light ? "rgba(248, 250, 253, 0.90)" : bgTop,
    cardBg: light ? "rgba(255, 255, 255, 0.84)" : "rgba(255, 255, 255, 0.06)",
    border: accent + "55",
    textMain: light ? "#111b27" : "#f4f8fc",
    textDim: light ? "#42546a" : "#9fb5ce",
    isLight: light
  };
}

export function resolveCanonicalPresetId(id) {
  if (!id || typeof id !== "string") return "m4_air_speakers_master";
  return LEGACY_PRESET_ALIASES[id] || id;
}

export function defaultConfig() {
  const m4 = BUILT_IN_PRESETS[0];
  return {
    dspEnabled: true,
    attachGlobalMix: true,
    activePresetId: m4.id,
    isModifiedFromPreset: false,
    bands: m4.bands.map((b) => ({ ...b })),
    preampDb: m4.preampDb,
    autoPreamp: true,
    bassBoostPercent: m4.bassBoostPercent,
    virtualizerPercent: m4.virtualizerPercent,
    orbit3dEnabled: false,
    orbit3dSpeedHz: 0.14,
    orbit3dDepthPercent: 80,
    stereoBalance: 0,
    binaural3dEnabled: false,
    binauralRoomSizePercent: 40,
    binauralSurroundIntensityPercent: 60,
    subBassPunchPercent: 0,
    fidelityEnhancerPercent: 0,
    nightModeEnabled: false,
    autoEqProfileId: null,
    limiterEnabled: true,
    mbcEnabled: true,
    stageMode: m4.stageMode,
    permanentBackgroundMode: true,
    ultraLowBatteryMode: true,
    stealthNotificationMode: true,
    backgroundTheme: "FROSTED_TRANSLUCENT_GLASS",
    customBackgroundPrimaryArgb: 0xff0a101d,
    customBackgroundSecondaryArgb: 0xff1a0b2e,
    customBackgroundSolidOnly: false,
    customThemeAccentArgb: 0xff00e5ff,
    visualizerEnabled: true,
    visualizerStyle: "BEZIER_FLUID_WAVE",
    visualizerPalette: "MATCH_THEME",
    visualizerSensitivity: 1.15,
    visualizerSmoothing: 0.58,
    edgeLightingEnabled: false,
    edgeOverlayOverOtherApps: false,
    edgeTriggerMode: "FULL_SPECTRUM",
    edgeThicknessDp: 2.6,
    edgeGlowBlurDp: 12.0,
    edgeOpacity: 0.85,
    edgeSpeed: 1.0,
    edgeColorTheme: "ADAPTIVE_THEME",
    edgeCustomColorArgb: 0xff00e5ff,
    autoDeviceSwitch: true,
    autoGenrePresetMode: false,
    hasCompletedOnboarding: false,
    devicePresetMap: {
      SPEAKER: "m4_air_speakers_master",
      WIRED_HEADPHONES: "harman_over_ear_2018",
      BLUETOOTH: "airpods_pro_2_adaptive",
      USB_DAC: "crinacle_ief_sub"
    },
    deviceProfileMemory: {},
    siteProfileMemory: {},
    customPresets: []
  };
}

export function sanitizeConfig(raw) {
  const base = defaultConfig();
  if (!raw || typeof raw !== "object") return base;
  const bands = Array.isArray(raw.bands) && raw.bands.length === 10
    ? raw.bands.map((b, idx) => ({
        index: idx,
        frequencyHz: ISO_FREQUENCIES[idx],
        gainDb: Math.round(Math.max(-12, Math.min(12, Number(b.gainDb) || 0)) * 10) / 10,
        qFactor: Math.round(Math.max(0.5, Math.min(4.0, Number(b.qFactor) || DEFAULT_Q)) * 100) / 100,
        enabled: b.enabled !== false
      }))
    : base.bands;

  const validTheme = BACKGROUND_THEMES.some((t) => t.key === raw.backgroundTheme)
    ? raw.backgroundTheme
    : base.backgroundTheme;

  return {
    ...base,
    ...raw,
    activePresetId: resolveCanonicalPresetId(raw.activePresetId),
    backgroundTheme: validTheme,
    permanentBackgroundMode: raw.permanentBackgroundMode !== undefined ? Boolean(raw.permanentBackgroundMode) : true,
    ultraLowBatteryMode: raw.ultraLowBatteryMode !== undefined ? Boolean(raw.ultraLowBatteryMode) : true,
    autoGenrePresetMode: Boolean(raw.autoGenrePresetMode),
    hasCompletedOnboarding: Boolean(raw.hasCompletedOnboarding),
    bands,
    preampDb: Math.max(-15, Math.min(15, Number(raw.preampDb) || 0)),
    bassBoostPercent: Math.max(0, Math.min(100, Number(raw.bassBoostPercent) || 0)),
    virtualizerPercent: Math.max(0, Math.min(100, Number(raw.virtualizerPercent) || 0)),
    orbit3dEnabled: Boolean(raw.orbit3dEnabled),
    orbit3dSpeedHz: Math.max(0.05, Math.min(0.5, raw.orbit3dSpeedHz !== undefined ? Number(raw.orbit3dSpeedHz) : 0.14)),
    orbit3dDepthPercent: Math.max(0, Math.min(100, raw.orbit3dDepthPercent !== undefined ? Number(raw.orbit3dDepthPercent) : 80)),
    stereoBalance: Math.max(-100, Math.min(100, Number(raw.stereoBalance) || 0)),
    binaural3dEnabled: Boolean(raw.binaural3dEnabled),
    binauralRoomSizePercent: Math.max(0, Math.min(100, raw.binauralRoomSizePercent !== undefined ? Number(raw.binauralRoomSizePercent) : 40)),
    binauralSurroundIntensityPercent: Math.max(0, Math.min(100, raw.binauralSurroundIntensityPercent !== undefined ? Number(raw.binauralSurroundIntensityPercent) : 60)),
    subBassPunchPercent: Math.max(0, Math.min(100, Number(raw.subBassPunchPercent) || 0)),
    fidelityEnhancerPercent: Math.max(0, Math.min(100, Number(raw.fidelityEnhancerPercent) || 0)),
    nightModeEnabled: Boolean(raw.nightModeEnabled),
    autoEqProfileId: typeof raw.autoEqProfileId === "string" && raw.autoEqProfileId ? raw.autoEqProfileId : null,
    deviceProfileMemory: raw.deviceProfileMemory && typeof raw.deviceProfileMemory === "object" ? raw.deviceProfileMemory : {},
    siteProfileMemory: raw.siteProfileMemory && typeof raw.siteProfileMemory === "object" ? raw.siteProfileMemory : {},
    customPresets: Array.isArray(raw.customPresets) ? raw.customPresets : []
  };
}

function aq(id, brand, model, category, preampDb, bandGainsDb) {
  return { id, brand, model, category, preampDb, bandGainsDb };
}

export const AUTOEQ_HEADPHONE_PROFILES = [
  aq("apple_airpods_pro_2", "Apple", "AirPods Pro 2 (USB-C / Lightning)", "TWS", -2.5, [1.8, 0.6, -1.4, -1.8, 0.2, 1.4, 2.2, 2.0, -1.2, 1.4]),
  aq("apple_airpods_pro_1", "Apple", "AirPods Pro (1st Gen)", "TWS", -3.2, [3.2, 1.4, -1.2, -1.6, 0.5, 1.8, 2.6, 2.2, -1.6, 1.8]),
  aq("apple_airpods_max", "Apple", "AirPods Max", "Over-Ear", -3.6, [2.2, 0.8, -1.6, -1.4, 0.6, 1.6, 3.2, 3.4, -0.8, 2.0]),
  aq("apple_airpods_4", "Apple", "AirPods 4 (ANC)", "TWS", -3.0, [3.4, 1.6, -1.8, -1.2, 0.4, 1.2, 2.4, 2.1, -1.0, 1.5]),
  aq("apple_earpods", "Apple", "EarPods (USB-C / 3.5mm)", "In-Ear", -4.2, [4.6, 2.4, -1.4, -2.0, 0.8, 1.6, 2.8, 2.2, -1.4, 2.4]),
  aq("sony_wh1000xm5", "Sony", "WH-1000XM5", "Over-Ear", -4.5, [1.2, -1.8, -4.2, -3.4, 0.6, 2.2, 3.8, 3.4, -0.6, 2.6]),
  aq("sony_wh1000xm4", "Sony", "WH-1000XM4", "Over-Ear", -5.2, [0.6, -2.6, -5.0, -3.8, 0.8, 2.4, 4.2, 3.6, -1.0, 2.8]),
  aq("sony_wf1000xm5", "Sony", "WF-1000XM5", "TWS", -3.8, [1.8, -0.6, -2.8, -2.4, 0.5, 1.8, 3.2, 3.0, -1.2, 2.2]),
  aq("sony_wf1000xm4", "Sony", "WF-1000XM4", "TWS", -4.0, [1.4, -1.2, -3.2, -2.6, 0.4, 1.6, 3.6, 3.4, -0.8, 2.4]),
  aq("bose_qc_ultra", "Bose", "QuietComfort Ultra Headphones", "Over-Ear", -3.4, [1.0, -1.2, -2.8, -2.2, 0.4, 1.8, 2.8, 2.6, -1.2, 1.8]),
  aq("bose_qc45", "Bose", "QuietComfort 45", "Over-Ear", -3.8, [2.4, 0.8, -1.8, -1.6, 0.2, 1.4, 2.4, -1.6, -2.4, 1.6]),
  aq("bose_qc_earbuds_2", "Bose", "QuietComfort Earbuds II", "TWS", -3.6, [0.8, -1.4, -3.2, -2.6, 0.6, 2.0, 3.0, 2.4, -1.0, 1.8]),
  aq("sennheiser_hd600", "Sennheiser", "HD 600", "Over-Ear", -4.8, [5.2, 3.6, 0.4, -1.2, -0.6, 0.4, 0.2, -1.4, 0.8, 2.4]),
  aq("sennheiser_hd650", "Sennheiser", "HD 650 / HD 6XX", "Over-Ear", -4.6, [5.0, 3.2, -0.4, -1.6, -0.4, 0.6, 1.2, 1.4, 1.6, 2.8]),
  aq("sennheiser_hd560s", "Sennheiser", "HD 560S", "Over-Ear", -3.2, [3.4, 2.0, 0.2, -0.6, 0.0, 0.4, -0.8, -1.8, 0.4, 1.4]),
  aq("sennheiser_momentum_4", "Sennheiser", "Momentum 4 Wireless", "Over-Ear", -4.2, [0.4, -2.0, -3.8, -2.6, 0.6, 2.0, 3.2, 2.8, -0.8, 2.0]),
  aq("sennheiser_ie200", "Sennheiser", "IE 200", "IEM", -2.8, [2.4, 1.2, -1.0, -1.2, 0.4, 1.4, 2.2, 1.6, -2.0, 1.4]),
  aq("oneplus_buds_pro_2", "OnePlus", "Buds Pro 2", "TWS", -4.0, [0.6, -1.6, -3.6, -2.8, 0.6, 2.0, 3.4, 2.8, -1.8, 1.6]),
  aq("oneplus_buds_3", "OnePlus", "Buds 3", "TWS", -3.8, [0.8, -1.4, -3.2, -2.6, 0.8, 2.2, 3.2, 2.6, -1.4, 1.8]),
  aq("samsung_buds2_pro", "Samsung", "Galaxy Buds2 Pro", "TWS", -2.6, [1.6, 0.4, -1.4, -1.6, 0.4, 1.4, 2.0, 1.2, -2.2, 1.2]),
  aq("samsung_buds3_pro", "Samsung", "Galaxy Buds3 Pro", "TWS", -2.8, [1.2, 0.2, -1.8, -1.8, 0.4, 1.6, 2.4, 1.8, -1.6, 1.4]),
  aq("nothing_ear_2", "Nothing", "Ear (2) / Ear (a)", "TWS", -3.4, [1.0, -1.0, -2.8, -2.4, 0.6, 2.0, 2.8, 2.2, -1.8, 1.6]),
  aq("boat_nirvana_ion", "boAt", "Nirvana Ion / Airdopes", "TWS", -5.0, [-0.8, -2.8, -4.6, -3.6, 0.8, 2.6, 4.0, 3.4, -1.6, 2.2]),
  aq("boat_rockerz_450", "boAt", "Rockerz 450 / 550", "Over-Ear", -5.4, [-1.0, -3.2, -5.0, -4.0, 1.0, 2.8, 4.2, 3.6, -1.2, 2.4]),
  aq("beyerdynamic_dt770_80", "Beyerdynamic", "DT 770 Pro (80 Ohm)", "Over-Ear", -3.6, [2.8, 0.6, -1.4, 0.8, 1.4, 1.2, 1.8, -1.2, -3.6, -1.2]),
  aq("beyerdynamic_dt990_250", "Beyerdynamic", "DT 990 Pro (250 Ohm)", "Over-Ear", -4.2, [4.0, 1.8, -1.6, -1.4, 0.8, 1.4, 2.0, -1.8, -4.4, -1.6]),
  aq("ath_m50x", "Audio-Technica", "ATH-M50x", "Over-Ear", -3.4, [1.4, -0.8, -2.6, -1.8, 0.8, 1.4, 2.2, 1.6, -2.0, 1.2]),
  aq("moondrop_chu_2", "Moondrop", "Chu II", "IEM", -2.2, [1.4, 0.4, -1.2, -1.0, 0.4, 1.2, 1.8, 1.2, -1.4, 1.0]),
  aq("moondrop_blessing_3", "Moondrop", "Blessing 3", "IEM", -2.4, [2.2, 1.2, -0.4, -0.6, 0.2, 0.8, 1.2, 0.6, -1.2, 1.0]),
  aq("kz_zs10_pro", "KZ", "ZS10 Pro", "IEM", -4.2, [1.2, -1.0, -2.6, -1.8, 1.2, 2.4, 1.6, -1.4, -3.4, 1.2]),
  aq("beats_studio_pro", "Beats", "Studio Pro", "Over-Ear", -3.2, [1.8, 0.4, -1.8, -1.6, 0.6, 1.8, 2.8, 2.4, -0.8, 1.6]),
  aq("jbl_tune_760nc", "JBL", "Tune 760NC / 770NC", "Over-Ear", -3.0, [1.4, -0.4, -2.0, -1.8, 0.4, 1.6, 2.4, 2.0, -1.2, 1.4])
];

const AUTOEQ_BY_ID = new Map(AUTOEQ_HEADPHONE_PROFILES.map((p) => [p.id, p]));

export function getAutoEqProfile(id) {
  return id ? AUTOEQ_BY_ID.get(id) || null : null;
}

export function searchAutoEqProfiles(query = "") {
  const q = String(query || "").trim().toLowerCase();
  if (!q) return AUTOEQ_HEADPHONE_PROFILES;
  const tokens = q.split(/\s+/);
  return AUTOEQ_HEADPHONE_PROFILES.filter((p) => {
    const hay = `${p.brand} ${p.model} ${p.category}`.toLowerCase();
    return tokens.every((t) => hay.includes(t));
  });
}

export function peakingSectionCoeffs(centerHz, gainDb, qFactor, sampleRate = 48000) {
  if (Math.abs(gainDb) < 0.005) {
    return { b0: 1, b1: 0, b2: 0, a1: 0, a2: 0 };
  }
  const fs = Math.max(sampleRate, 8000);
  const fc = Math.max(16, Math.min(fs * 0.46, centerHz));
  const q = Math.max(0.5, Math.min(4.0, qFactor));
  const A = Math.pow(10, gainDb / 40);
  const w0 = (2 * Math.PI * fc) / fs;
  const cosW0 = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);

  const b0 = 1 + alpha * A;
  const b1 = -2 * cosW0;
  const b2 = 1 - alpha * A;
  const a0 = 1 + alpha / A;
  const a1 = -2 * cosW0;
  const a2 = 1 - alpha / A;

  return { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0 };
}

export function subBassShelfCoeffs(bassBoostPercent, sampleRate = 48000) {
  const shelfDb = (Math.max(0, Math.min(100, bassBoostPercent)) / 100) * 7.5;
  if (shelfDb < 0.02) {
    return { b0: 1, b1: 0, b2: 0, a1: 0, a2: 0 };
  }
  const fs = Math.max(sampleRate, 8000);
  const fc = 85.0;
  const q = 0.72;
  const A = Math.pow(10, shelfDb / 40);
  const w0 = (2 * Math.PI * fc) / fs;
  const cosW0 = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);
  const twoSqrt = 2 * Math.sqrt(A) * alpha;

  const b0 = A * ((A + 1) - (A - 1) * cosW0 + twoSqrt);
  const b1 = 2 * A * ((A - 1) - (A + 1) * cosW0);
  const b2 = A * ((A + 1) - (A - 1) * cosW0 - twoSqrt);
  const a0 = (A + 1) + (A - 1) * cosW0 + twoSqrt;
  const a1 = -2 * ((A - 1) + (A + 1) * cosW0);
  const a2 = (A + 1) + (A - 1) * cosW0 - twoSqrt;

  return { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0 };
}

export function evalSectionMagnitudeDb(s, freqHz, sampleRate = 48000) {
  const w = (2 * Math.PI * Math.max(16, Math.min(sampleRate * 0.48, freqHz))) / sampleRate;
  const c1 = Math.cos(w);
  const s1 = Math.sin(w);
  const c2 = Math.cos(2 * w);
  const s2 = Math.sin(2 * w);

  const numRe = s.b0 + s.b1 * c1 + s.b2 * c2;
  const numIm = -(s.b1 * s1 + s.b2 * s2);
  const denRe = 1 + s.a1 * c1 + s.a2 * c2;
  const denIm = -(s.a1 * s1 + s.a2 * s2);

  const magSq = Math.max((numRe * numRe + numIm * numIm) / Math.max(denRe * denRe + denIm * denIm, 1e-18), 1e-18);
  return 10 * Math.log10(magSq);
}

export function compositeResponseCurve(bands, bassBoostPercent = 0, pointCount = 160, sampleRate = 48000, autoEqProfileId = null) {
  const shelf = subBassShelfCoeffs(bassBoostPercent, sampleRate);
  const peaks = (bands || [])
    .filter((b) => b.enabled !== false)
    .map((b) => peakingSectionCoeffs(b.frequencyHz, b.gainDb, b.qFactor, sampleRate));
  const autoProfile = getAutoEqProfile(autoEqProfileId);
  const autoPeaks = autoProfile
    ? autoProfile.bandGainsDb.map((g, idx) => peakingSectionCoeffs(ISO_FREQUENCIES[idx], g, DEFAULT_Q, sampleRate))
    : [];

  const lnMin = Math.log(20);
  const lnMax = Math.log(20000);
  const out = [];
  for (let i = 0; i < pointCount; i++) {
    const t = i / Math.max(pointCount - 1, 1);
    const freqHz = Math.exp(lnMin + t * (lnMax - lnMin));
    let gainDb = evalSectionMagnitudeDb(shelf, freqHz, sampleRate);
    for (const ap of autoPeaks) {
      gainDb += evalSectionMagnitudeDb(ap, freqHz, sampleRate);
    }
    for (const p of peaks) {
      gainDb += evalSectionMagnitudeDb(p, freqHz, sampleRate);
    }
    out.push({ freqHz, gainDb });
  }
  return out;
}

export function maxPositivePeakDb(bands, bassBoostPercent = 0, autoEqProfileId = null) {
  const curve = compositeResponseCurve(bands, bassBoostPercent, 140, 48000, autoEqProfileId);
  let maxDb = 0;
  for (const pt of curve) {
    if (pt.gainDb > maxDb) maxDb = pt.gainDb;
  }
  return maxDb;
}

export function effectivePreampDb(manualPreampDb, autoPreamp, bands, bassBoostPercent = 0, autoEqProfileId = null) {
  const clamped = Math.max(-15, Math.min(15, Number(manualPreampDb) || 0));
  if (!autoPreamp) return clamped;
  const peak = maxPositivePeakDb(bands, bassBoostPercent, autoEqProfileId);
  const headroomCeiling = peak > 0.05 ? -(peak + 0.2) : 0;
  const safe = Math.min(clamped - (peak > 0.05 ? peak + 0.2 : 0), headroomCeiling);
  return Math.max(-24, Math.min(15, Math.round(safe * 10) / 10));
}

export function parseAutoEqText(rawText, suggestedName = "AutoEQ Import") {
  const trimmed = String(rawText || "").trim();
  if (!trimmed) {
    throw new Error("Empty AutoEQ text file");
  }

  const lines = trimmed
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter((l) => l.length > 0 && !l.startsWith("#"));

  const graphicLine = lines.find((l) => /^graphiceq:/i.test(l));
  if (graphicLine) {
    const payload = graphicLine.slice(graphicLine.indexOf(":") + 1).trim();
    const points = parseFreqPairs(payload);
    if (points.length < 3) {
      throw new Error("GraphicEQ line requires at least 3 valid frequency-gain pairs");
    }
    return buildPresetFromPoints(points, suggestedName);
  }

  const filterRegex = /Filter\s+\d+\s*:\s*ON\s+(PK|PEQ|LSC|LS|HSC|HS)\s+Fc\s+([0-9.]+)\s*Hz\s+Gain\s+([+-]?[0-9.]+)\s*dB(?:\s+(?:Q|BW\s+Oct)\s+([0-9.]+))?/i;
  const preampRegex = /Preamp\s*:\s*([+-]?[0-9.]+)\s*dB/i;
  const filters = [];
  let explicitPreamp = 0;

  for (const line of lines) {
    const pm = line.match(preampRegex);
    if (pm) explicitPreamp = parseFloat(pm[1]) || 0;
    const fm = line.match(filterRegex);
    if (fm) {
      filters.push({
        type: fm[1].toUpperCase(),
        fc: parseFloat(fm[2]),
        gainDb: parseFloat(fm[3]),
        q: fm[4] ? parseFloat(fm[4]) : 0.707
      });
    }
  }

  if (filters.length > 0) {
    return buildPresetFromApoFilters(filters, explicitPreamp, suggestedName);
  }

  const fallback = parseFreqPairs(trimmed);
  if (fallback.length >= 5) {
    return buildPresetFromPoints(fallback, suggestedName);
  }

  throw new Error("Unrecognized AutoEQ format. Expected 'GraphicEQ:' or Parametric APO filters.");
}

function parseFreqPairs(payload) {
  const map = new Map();
  for (const seg of payload.split(/[;\n]/)) {
    const tokens = seg.trim().split(/[\s,]+/).filter(Boolean);
    if (tokens.length < 2) continue;
    const freqHz = Number(tokens[0]);
    const gainDb = Number(tokens[1]);
    if (Number.isFinite(freqHz) && Number.isFinite(gainDb) && freqHz >= 10 && freqHz <= 24000 && gainDb >= -40 && gainDb <= 40) {
      map.set(freqHz, gainDb);
    }
  }
  return Array.from(map.entries())
    .map(([freqHz, gainDb]) => ({ freqHz, gainDb }))
    .sort((a, b) => a.freqHz - b.freqHz);
}

function interpolateLogFreq(points, targetHz) {
  if (targetHz <= points[0].freqHz) return points[0].gainDb;
  if (targetHz >= points[points.length - 1].freqHz) return points[points.length - 1].gainDb;
  const targetLn = Math.log(targetHz);
  for (let i = 0; i < points.length - 1; i++) {
    const l = points[i];
    const r = points[i + 1];
    if (targetHz >= l.freqHz && targetHz <= r.freqHz) {
      const span = Math.max(Math.log(r.freqHz) - Math.log(l.freqHz), 1e-9);
      const t = Math.max(0, Math.min(1, (targetLn - Math.log(l.freqHz)) / span));
      return l.gainDb + t * (r.gainDb - l.gainDb);
    }
  }
  return 0;
}

function buildPresetFromPoints(points, suggestedName) {
  const gains = points.map((p) => p.gainDb);
  const maxGain = Math.max(...gains);
  const minGain = Math.min(...gains);
  let offset = 0;
  if (maxGain <= 0.2 && minGain < -6.0) {
    const mids = points.filter((p) => p.freqHz >= 100 && p.freqHz <= 6000);
    const avg = mids.length > 0
      ? mids.reduce((acc, p) => acc + p.gainDb, 0) / mids.length
      : (maxGain + minGain) / 2;
    offset = -avg;
  }

  const bands = ISO_FREQUENCIES.map((frequencyHz, index) => {
    const raw = interpolateLogFreq(points, frequencyHz) + offset;
    return {
      index,
      frequencyHz,
      gainDb: Math.round(Math.max(-12, Math.min(12, raw)) * 10) / 10,
      qFactor: points.length > 20 ? 1.41 : 1.35,
      enabled: true
    };
  });

  const cleanName = String(suggestedName || "AutoEQ Import").replace(/\.txt$/i, "").trim() || "AutoEQ Import";
  const randomSuffix = Math.random().toString(16).slice(2, 10);
  return {
    id: `custom_${randomSuffix}`,
    name: cleanName,
    subtitle: `Imported from ${points.length}-band AutoEQ GraphicEQ profile`,
    category: "Imported",
    isBuiltIn: false,
    bands,
    preampDb: 0,
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  };
}

function evaluateApoFilterDb(filter, evalHz) {
  if (Math.abs(filter.gainDb) < 0.01) return 0;
  const fs = 48000;
  const A = Math.pow(10, filter.gainDb / 40);
  const w0 = (2 * Math.PI * Math.max(20, Math.min(20000, filter.fc))) / fs;
  const cosW0 = Math.cos(w0);
  const sinW0 = Math.sin(w0);
  const q = Math.max(0.2, Math.min(10, filter.q));
  const alpha = sinW0 / (2 * q);

  let b0, b1, b2, a0, a1, a2;
  if (filter.type === "LSC" || filter.type === "LS") {
    const twoSqrt = 2 * Math.sqrt(A) * alpha;
    b0 = A * ((A + 1) - (A - 1) * cosW0 + twoSqrt);
    b1 = 2 * A * ((A - 1) - (A + 1) * cosW0);
    b2 = A * ((A + 1) - (A - 1) * cosW0 - twoSqrt);
    a0 = (A + 1) + (A - 1) * cosW0 + twoSqrt;
    a1 = -2 * ((A - 1) + (A + 1) * cosW0);
    a2 = (A + 1) + (A - 1) * cosW0 - twoSqrt;
  } else if (filter.type === "HSC" || filter.type === "HS") {
    const twoSqrt = 2 * Math.sqrt(A) * alpha;
    b0 = A * ((A + 1) + (A - 1) * cosW0 + twoSqrt);
    b1 = -2 * A * ((A - 1) + (A + 1) * cosW0);
    b2 = A * ((A + 1) + (A - 1) * cosW0 - twoSqrt);
    a0 = (A + 1) - (A - 1) * cosW0 + twoSqrt;
    a1 = 2 * ((A - 1) - (A + 1) * cosW0);
    a2 = (A + 1) - (A - 1) * cosW0 - twoSqrt;
  } else {
    b0 = 1 + alpha * A;
    b1 = -2 * cosW0;
    b2 = 1 - alpha * A;
    a0 = 1 + alpha / A;
    a1 = -2 * cosW0;
    a2 = 1 - alpha / A;
  }

  return evalSectionMagnitudeDb(
    { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0 },
    evalHz,
    fs
  );
}

function buildPresetFromApoFilters(filters, explicitPreamp, suggestedName) {
  const bands = ISO_FREQUENCIES.map((frequencyHz, index) => {
    let sumDb = 0;
    for (const f of filters) sumDb += evaluateApoFilterDb(f, frequencyHz);
    let nearestPeak = null;
    let bestDist = Infinity;
    for (const f of filters) {
      if (f.type === "PK" || f.type === "PEQ") {
        const d = Math.abs(Math.log(f.fc) - Math.log(frequencyHz));
        if (d < bestDist) {
          bestDist = d;
          nearestPeak = f;
        }
      }
    }
    const tunedQ = nearestPeak && bestDist < 0.25
      ? Math.max(0.5, Math.min(4.0, nearestPeak.q))
      : DEFAULT_Q;

    return {
      index,
      frequencyHz,
      gainDb: Math.round(Math.max(-12, Math.min(12, sumDb)) * 10) / 10,
      qFactor: Math.round(tunedQ * 100) / 100,
      enabled: true
    };
  });

  const cleanName = String(suggestedName || "AutoEQ Parametric").replace(/\.txt$/i, "").trim() || "AutoEQ Parametric";
  const randomSuffix = Math.random().toString(16).slice(2, 10);
  return {
    id: `custom_${randomSuffix}`,
    name: cleanName,
    subtitle: `Imported from ${filters.length}-filter Parametric AutoEQ profile`,
    category: "Imported",
    isBuiltIn: false,
    bands,
    preampDb: explicitPreamp < 0 ? 0 : Math.max(-15, Math.min(15, explicitPreamp)),
    autoPreamp: true,
    bassBoostPercent: 0,
    virtualizerPercent: 0,
    limiterEnabled: true,
    stageMode: "POST_EQ_ONLY"
  };
}

export function exportGraphicEqText(preset) {
  const pairs = (preset.bands || []).map((b, idx) => {
    const f = Math.round(b.frequencyHz || ISO_FREQUENCIES[idx]);
    const g = Number(b.gainDb || 0).toFixed(1);
    return `${f} ${g}`;
  });
  return `GraphicEQ: ${pairs.join("; ")}\n`;
}

export function createBackupPayload(config) {
  const clean = sanitizeConfig(config);
  return {
    version: 3,
    exportedAtEpochMs: Date.now(),
    activePresetId: clean.activePresetId,
    autoDeviceSwitch: clean.autoDeviceSwitch,
    devicePresetMap: clean.devicePresetMap,
    customPresets: clean.customPresets,
    currentConfig: clean
  };
}

export function mergeBackupPayload(currentConfig, rawJsonString) {
  const parsed = typeof rawJsonString === "string" ? JSON.parse(rawJsonString) : rawJsonString;
  if (!parsed || typeof parsed !== "object") {
    throw new Error("Invalid JSON backup payload");
  }
  const incomingPresets = Array.isArray(parsed.customPresets) ? parsed.customPresets : [];
  const base = parsed.currentConfig ? sanitizeConfig(parsed.currentConfig) : sanitizeConfig(currentConfig);
  const existingIds = new Set((base.customPresets || []).map((p) => p.id));
  for (const p of incomingPresets) {
    if (p && p.id && !existingIds.has(p.id)) {
      base.customPresets.push({ ...p, isBuiltIn: false });
      existingIds.add(p.id);
    }
  }
  if (parsed.devicePresetMap && typeof parsed.devicePresetMap === "object") {
    base.devicePresetMap = { ...base.devicePresetMap, ...parsed.devicePresetMap };
  }
  return sanitizeConfig(base);
}

const PRE_EQ_FFT_LEN = 1024;
const HANN_WINDOW = (() => {
  const w = new Float64Array(PRE_EQ_FFT_LEN);
  for (let i = 0; i < PRE_EQ_FFT_LEN; i++) {
    w[i] = 0.5 * (1 - Math.cos((2 * Math.PI * i) / (PRE_EQ_FFT_LEN - 1)));
  }
  return w;
})();

function radix2Fft(re, im) {
  const n = re.length;
  let j = 0;
  for (let i = 1; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      const tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      const ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const halfLen = len >> 1;
    const angle = (-2 * Math.PI) / len;
    const wLenRe = Math.cos(angle);
    const wLenIm = Math.sin(angle);
    for (let i = 0; i < n; i += len) {
      let wRe = 1;
      let wIm = 0;
      for (let k = 0; k < halfLen; k++) {
        const uRe = re[i + k];
        const uIm = im[i + k];
        const vRe = re[i + k + halfLen] * wRe - im[i + k + halfLen] * wIm;
        const vIm = re[i + k + halfLen] * wIm + im[i + k + halfLen] * wRe;
        re[i + k] = uRe + vRe;
        im[i + k] = uIm + vIm;
        re[i + k + halfLen] = uRe - vRe;
        im[i + k + halfLen] = uIm - vIm;
        const nextWRe = wRe * wLenRe - wIm * wLenIm;
        wIm = wRe * wLenIm + wIm * wLenRe;
        wRe = nextWRe;
      }
    }
  }
}

function clamp01(v) {
  return v < 0 ? 0 : (v > 1 ? 1 : v);
}

/**
 * Calibrated 5-band Pre-EQ perceptual feature extractor (<105 Hz 2-pole LP + octave-normalized bands).
 * Mirrors macOS AccelerateDspKernel.snapshotPreEqFeatures().
 */
export function extractPreEqFeaturesFromPcm(samples, sampleRate = 48000) {
  const inactive = {
    sub: 0.2,
    midBass: 0.2,
    vocal: 0.2,
    presence: 0.2,
    air: 0.2,
    rms: 0.0,
    crest: 0.0,
    centroid: 0.4,
    isActive: false
  };
  if (!samples || samples.length === 0) return inactive;

  const sr = Number(sampleRate) > 0 ? Number(sampleRate) : 48000;
  const n = PRE_EQ_FFT_LEN;
  const startOffset = samples.length > n ? samples.length - n : 0;
  const copyLen = Math.min(n, samples.length);

  // 2-pole cascaded LP (<105 Hz) cleanly isolates true sub-bass (20-105 Hz) with -39 dB/1kHz rejection.
  const subCutoffAlpha = 1.0 - Math.exp((-2.0 * Math.PI * 105.0) / sr);
  let lp1 = 0.0;
  let lp2 = 0.0;
  let subSumSq = 0.0;
  let sumSq = 0.0;
  let peak = 0.0;
  const warmupSamples = 64;

  const re = new Float64Array(n);
  const im = new Float64Array(n);

  for (let i = 0; i < n; i++) {
    const s = i < copyLen ? (Number(samples[startOffset + i]) || 0) : 0;
    const absS = Math.abs(s);
    if (absS > peak) peak = absS;
    sumSq += s * s;

    lp1 += subCutoffAlpha * (s - lp1);
    lp2 += subCutoffAlpha * (lp1 - lp2);
    if (i >= warmupSamples) {
      subSumSq += lp2 * lp2;
    }
    re[i] = s * HANN_WINDOW[i];
  }

  const rms = Math.sqrt(sumSq / n);
  if (rms < 0.0004) return inactive;

  const subRms = Math.sqrt(subSumSq / (n - warmupSamples));
  radix2Fft(re, im);

  const half = n >> 1;
  const binHz = sr / n;
  let pMid = 0;
  let pVoc = 0;
  let pPre = 0;
  let pAir = 0;
  let weightedFreqSum = 0;
  let totalWeight = 0;

  for (let k = 1; k < half; k++) {
    const freq = k * binHz;
    if (freq > 16000.0) continue;
    const mag = Math.hypot(re[k], im[k]) / n;
    const power = mag * mag;

    weightedFreqSum += Math.log2(Math.max(freq, 40.0) / 40.0) * power;
    totalWeight += power;

    if (freq >= 120.0 && freq < 310.0) {
      pMid += power;
    } else if (freq >= 310.0 && freq < 2400.0) {
      pVoc += power;
    } else if (freq >= 2400.0 && freq < 6000.0) {
      pPre += power;
    } else if (freq >= 6000.0) {
      pAir += power;
    }
  }

  // Calibrated perceptual band weights (balanced pink spectrum yields ~0.20 per band)
  const bSub = subRms * 0.45;
  const bMid = Math.sqrt(Math.max(pMid, 0.0)) * 0.72;
  const bVoc = Math.sqrt(Math.max(pVoc, 0.0)) * 1.05;
  const bPre = Math.sqrt(Math.max(pPre, 0.0)) * 2.20;
  const bAir = Math.sqrt(Math.max(pAir, 0.0)) * 2.85;
  const sumBands = bSub + bMid + bVoc + bPre + bAir;

  if (sumBands <= 0.00008) return inactive;

  const normCentroid = totalWeight > 0 ? clamp01((weightedFreqSum / totalWeight) / 8.64) : 0.45;
  const normRms = clamp01(rms * 3.8);
  const crestRaw = rms > 0.001 ? peak / rms : 1.0;
  const normCrest = clamp01((crestRaw - 1.4) / 4.2);

  return {
    sub: bSub / sumBands,
    midBass: bMid / sumBands,
    vocal: bVoc / sumBands,
    presence: bPre / sumBands,
    air: bAir / sumBands,
    rms: normRms,
    crest: normCrest,
    centroid: normCentroid,
    isActive: true
  };
}

const AUTO_GENRE_PROTOTYPES = [
  { id: "sub_bass_cannon_808",       sub: 0.46, midBass: 0.24, vocal: 0.12, presence: 0.10, air: 0.08, rms: 0.55, crest: 0.55 },
  { id: "punchy_club_edm",           sub: 0.32, midBass: 0.20, vocal: 0.14, presence: 0.16, air: 0.18, rms: 0.60, crest: 0.50 },
  { id: "rock_metal_clarity",        sub: 0.10, midBass: 0.22, vocal: 0.20, presence: 0.30, air: 0.18, rms: 0.62, crest: 0.48 },
  { id: "podcast_clear_speech",      sub: 0.05, midBass: 0.14, vocal: 0.54, presence: 0.22, air: 0.05, rms: 0.35, crest: 0.32 },
  { id: "acoustic_ghazal_unplugged", sub: 0.06, midBass: 0.15, vocal: 0.26, presence: 0.24, air: 0.29, rms: 0.34, crest: 0.30 },
  { id: "bollywood_hindi_vocals",    sub: 0.12, midBass: 0.18, vocal: 0.30, presence: 0.27, air: 0.13, rms: 0.48, crest: 0.35 },
  { id: "lofi_chill_fletcher",       sub: 0.20, midBass: 0.34, vocal: 0.28, presence: 0.12, air: 0.06, rms: 0.22, crest: 0.24 },
  { id: "dolby_cinema_pro",          sub: 0.22, midBass: 0.18, vocal: 0.22, presence: 0.19, air: 0.19, rms: 0.45, crest: 0.42 }
];

export function classifyAudioRatiosToPresetId(
  { sub, midBass, vocal, presence, air, rms = 0.45, crest = 0.38 },
  activePresetId = null
) {
  let bestId = "m4_air_speakers_master";
  let bestScore = -Infinity;
  for (const p of AUTO_GENRE_PROTOTYPES) {
    const dSub = sub - p.sub;
    const dMid = midBass - p.midBass;
    const dVoc = vocal - p.vocal;
    const dPre = presence - p.presence;
    const dAir = air - p.air;
    const dRms = rms - p.rms;
    const dCrest = crest - p.crest;
    const d2 =
      2.2 * dSub * dSub +
      1.4 * dMid * dMid +
      1.8 * dVoc * dVoc +
      1.8 * dPre * dPre +
      1.6 * dAir * dAir +
      0.35 * dRms * dRms +
      0.35 * dCrest * dCrest;
    let score = -d2;
    if (activePresetId && p.id === activePresetId) {
      score += 0.004;
    }
    if (score > bestScore) {
      bestScore = score;
      bestId = p.id;
    }
  }
  return bestId;
}

export class SmartAutoPresetTracker {
  constructor({ emaAlpha = 0.36 } = {}) {
    this.emaAlpha = emaAlpha;
    this.reset();
  }

  reset() {
    this.initialized = false;
    this.isStandby = true;
    this.ema = { sub: 0.2, midBass: 0.2, vocal: 0.2, presence: 0.2, air: 0.2, rms: 0.0, crest: 0.0, centroid: 0.4 };
    this.pendingPresetId = null;
    this.pendingVotes = 0;
  }

  evaluate(input, currentPresetId, options = {}) {
    if (!input) {
      this.pendingPresetId = null;
      this.pendingVotes = 0;
      this.isStandby = true;
      return null;
    }

    const features = input.pcm
      ? extractPreEqFeaturesFromPcm(input.pcm, input.sampleRate || 48000)
      : input;

    if (!features || !features.isActive) {
      this.pendingPresetId = null;
      this.pendingVotes = 0;
      this.isStandby = true;
      return null;
    }

    if (!this.initialized) {
      this.ema = {
        sub: features.sub,
        midBass: features.midBass,
        vocal: features.vocal,
        presence: features.presence,
        air: features.air,
        rms: features.rms,
        crest: features.crest,
        centroid: features.centroid ?? 0.45
      };
      this.initialized = true;
    } else {
      const a = this.emaAlpha;
      this.ema.sub += a * (features.sub - this.ema.sub);
      this.ema.midBass += a * (features.midBass - this.ema.midBass);
      this.ema.vocal += a * (features.vocal - this.ema.vocal);
      this.ema.presence += a * (features.presence - this.ema.presence);
      this.ema.air += a * (features.air - this.ema.air);
      this.ema.rms += a * (features.rms - this.ema.rms);
      this.ema.crest += a * (features.crest - this.ema.crest);
      if (features.centroid !== undefined) {
        this.ema.centroid += a * (features.centroid - this.ema.centroid);
      }
    }

    const targetId = classifyAudioRatiosToPresetId(this.ema, currentPresetId);
    if (targetId === currentPresetId) {
      this.pendingPresetId = null;
      this.pendingVotes = 0;
      this.isStandby = false;
      return null;
    }

    if (this.pendingPresetId === targetId) {
      this.pendingVotes += 1;
    } else {
      this.pendingPresetId = targetId;
      this.pendingVotes = 1;
    }

    const requiredVotes = (this.isStandby || options.isStandby) ? 1 : 2;
    if (this.pendingVotes >= requiredVotes) {
      this.pendingPresetId = null;
      this.pendingVotes = 0;
      this.isStandby = false;
      return targetId;
    }
    return null;
  }
}
