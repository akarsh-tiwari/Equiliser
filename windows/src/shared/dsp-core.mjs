import {
  AUTOEQ_HEADPHONE_PROFILES,
  BUILT_IN_PRESETS,
  DEFAULT_Q,
  ISO_FREQUENCIES,
  ISO_FULL_LABELS,
  ISO_SHORT_LABELS,
  LEGACY_PRESET_ALIASES,
  SmartAutoPresetTracker,
  classifyAudioRatiosToPresetId,
  compositeResponseCurve,
  createBackupPayload,
  effectivePreampDb,
  exportGraphicEqText,
  getAutoEqProfile,
  mergeBackupPayload,
  parseAutoEqText,
  resolveCanonicalPresetId,
  sanitizeConfig,
  searchAutoEqProfiles
} from "./safari-dsp-core.mjs";

export function resolvePresetId(id) {
  return resolveCanonicalPresetId(id);
}

export function computeEffectivePreampDb(cfg) {
  return effectivePreampDb(
    cfg?.preampDb ?? 0,
    cfg?.autoPreamp ?? true,
    cfg?.bands || [],
    cfg?.bassBoostPercent ?? 0,
    cfg?.autoEqProfileId ?? null
  );
}

export function computeFrequencyResponseCurve(cfg, sampleRate = 48000, pointCount = 72) {
  return compositeResponseCurve(
    cfg?.bands || [],
    cfg?.bassBoostPercent ?? 0,
    pointCount,
    sampleRate,
    cfg?.autoEqProfileId ?? null
  ).map((p) => ({
    freqHz: p.freqHz,
    gainDb: p.gainDb
  }));
}

export function parseAutoEqProfile(rawText, suggestedName) {
  return parseAutoEqText(rawText, suggestedName);
}

export {
  AUTOEQ_HEADPHONE_PROFILES,
  BUILT_IN_PRESETS,
  DEFAULT_Q,
  ISO_FREQUENCIES,
  ISO_FULL_LABELS,
  ISO_SHORT_LABELS,
  LEGACY_PRESET_ALIASES,
  SmartAutoPresetTracker,
  classifyAudioRatiosToPresetId,
  createBackupPayload,
  exportGraphicEqText,
  getAutoEqProfile,
  mergeBackupPayload,
  sanitizeConfig,
  searchAutoEqProfiles
};

export const APP_BACKGROUND_THEMES = [
  {
    id: "AMOLED_PITCH_BLACK",
    title: "Pure AMOLED Pitch Black",
    shortLabel: "AMOLED #000",
    subtitle: "True #000000 zero-glow OLED battery saver",
    accentPrimary: "#00E5FF",
    accentSecondary: "#00E676"
  },
  {
    id: "FROSTED_TRANSLUCENT_GLASS",
    title: "Frosted Windows Translucent Glass",
    shortLabel: "Frosted Glass",
    subtitle: "Windows 11 Mica/Acrylic dark glassmorphism",
    accentPrimary: "#38BDF8",
    accentSecondary: "#34D399"
  },
  {
    id: "MIDNIGHT_CYBERPUNK_NEON",
    title: "Midnight Cyberpunk Neon",
    shortLabel: "Cyberpunk",
    subtitle: "Deep neon magenta-cyan dark gradient",
    accentPrimary: "#FF2A85",
    accentSecondary: "#00F0FF"
  },
  {
    id: "WARM_STUDIO_AMBER",
    title: "Warm Studio Amber / Vinyl",
    shortLabel: "Studio Amber",
    subtitle: "Analog vacuum-tube gold & vinyl walnut",
    accentPrimary: "#FFB300",
    accentSecondary: "#FF6D00"
  },
  {
    id: "MINIMALIST_LIGHT_SILVER",
    title: "Minimalist Light / Clean Silver",
    shortLabel: "Clean Silver",
    subtitle: "Crisp daylight studio silver",
    accentPrimary: "#0284C7",
    accentSecondary: "#10B981"
  },
  {
    id: "CUSTOM_GRADIENT",
    title: "Custom Gradient & Solid",
    shortLabel: "Custom",
    subtitle: "Custom gradient or solid background + accent",
    accentPrimary: "#7C4DFF",
    accentSecondary: "#00E5FF"
  }
];

export const VISUALIZER_STYLES = [
  { id: "CLASSIC_BARS", title: "Classic Spectrum Bars", shortLabel: "Bars" },
  { id: "CIRCULAR_HALO", title: "Circular Radial Halo", shortLabel: "Radial Halo" },
  { id: "SUB_BASS_EARTHQUAKE", title: "Sub-Bass Earthquake Wave", shortLabel: "Bass Quake" },
  { id: "BEZIER_FLUID_WAVE", title: "Smooth Bezier Fluid Wave", shortLabel: "Fluid Silk" },
  { id: "MIRROR_SYMMETRICAL", title: "Mirror Symmetrical Bars", shortLabel: "Mirror" },
  { id: "PARTICLE_STARBURST", title: "Particle Starburst", shortLabel: "Starburst" },
  { id: "RETRO_LED_VU", title: "Retro LED VU Matrix", shortLabel: "Retro LED" },
  { id: "MINIMAL_VOCAL_LINE", title: "Minimalist Vocal Line", shortLabel: "Vocal Line" }
];

export const VISUALIZER_PALETTES = [
  { id: "MATCH_THEME", title: "Match Background Theme" },
  { id: "CYAN_EMERALD", title: "Cyan / Mint" },
  { id: "NEON_PURPLE_PINK", title: "Ultraviolet / Rose" },
  { id: "FIRE_GOLD", title: "Solar Gold" },
  { id: "ADAPTIVE_ACCENT", title: "Windows Accent" }
];

export const EDGE_TRIGGER_MODES = [
  { id: "FULL_SPECTRUM", shortLabel: "Bass + Vocals" },
  { id: "BASS_ONLY", shortLabel: "Bass Only (20–150 Hz)" },
  { id: "VOCALS_ONLY", shortLabel: "Vocals Only (1–8 kHz)" }
];

export const EDGE_COLOR_THEMES = [
  { id: "ADAPTIVE_THEME", title: "Match Theme" },
  { id: "CYBER_CYAN", title: "Cyber Cyan" },
  { id: "RGB_SPECTRUM", title: "Liquid Spectrum" },
  { id: "BASS_RED_GOLD", title: "Warm Amber-Crimson" },
  { id: "AMOLED_WHITE", title: "Starlight Silver" },
  { id: "CUSTOM", title: "Custom Color" }
];

export function createDefaultWindowsConfig() {
  const base = sanitizeConfig({});
  return {
    ...base,
    activePresetId: "harman_over_ear_2018",
    hasCompletedOnboarding: false,
    autoGenrePresetMode: false,
    orbit3dEnabled: false,
    orbit3dSpeedHz: 0.14,
    orbit3dDepthPercent: 80,
    stereoBalance: 0,
    backgroundTheme: "AMOLED_PITCH_BLACK",
    customBgStart: "#0A0E1A",
    customBgEnd: "#170B2B",
    customAccent: "#7C4DFF",
    visualizerStyle: "CLASSIC_BARS",
    visualizerPalette: "MATCH_THEME",
    visualizerEnabled: true,
    edgeGlow: {
      enabled: true,
      triggerMode: "FULL_SPECTRUM",
      colorTheme: "ADAPTIVE_THEME",
      customColor: "#00E5FF",
      secondaryColor: "#FF2A85",
      thicknessDp: 4,
      cornerRadiusDp: 16,
      glowSpreadDp: 18,
      opacity: 0.85,
      beatSensitivity: 1.25,
      multiMonitor: true
    },
    launchAtStartup: false,
    minimizeToTray: true,
    pauseWhenIdle: true,
    apoIntegration: false,
    uiSoundsEnabled: true,
    selectedDeviceId: "",
    renderDeviceId: "",
    perAppRules: {},
    deviceProfileMemory: {},
    globalHotkeys: {
      enabled: true,
      toggleBypass: "CommandOrControl+Alt+E",
      toggleSurround: "CommandOrControl+Alt+3",
      toggleNightMode: "CommandOrControl+Alt+N",
      cyclePreset: "CommandOrControl+Alt+P"
    }
  };
}

export function sanitizeWindowsConfig(raw) {
  const base = sanitizeConfig(raw || {});
  const def = createDefaultWindowsConfig();
  const src = raw && typeof raw === "object" ? raw : {};

  const themeIds = new Set(APP_BACKGROUND_THEMES.map((t) => t.id));
  const vizIds = new Set(VISUALIZER_STYLES.map((v) => v.id));
  const palIds = new Set(VISUALIZER_PALETTES.map((p) => p.id));
  const trigIds = new Set(EDGE_TRIGGER_MODES.map((m) => m.id));
  const edgeColIds = new Set(EDGE_COLOR_THEMES.map((c) => c.id));

  const eg = src.edgeGlow && typeof src.edgeGlow === "object" ? src.edgeGlow : {};

  return {
    ...base,
    hasCompletedOnboarding: Boolean(src.hasCompletedOnboarding),
    autoGenrePresetMode: Boolean(src.autoGenrePresetMode),
    orbit3dEnabled: Boolean(src.orbit3dEnabled),
    orbit3dSpeedHz: clampNum(src.orbit3dSpeedHz, 0.05, 0.50, def.orbit3dSpeedHz),
    orbit3dDepthPercent: clampNum(src.orbit3dDepthPercent, 15, 100, def.orbit3dDepthPercent),
    stereoBalance: clampNum(src.stereoBalance, -100, 100, def.stereoBalance),
    backgroundTheme: themeIds.has(src.backgroundTheme) ? src.backgroundTheme : def.backgroundTheme,
    customBgStart: typeof src.customBgStart === "string" ? src.customBgStart : def.customBgStart,
    customBgEnd: typeof src.customBgEnd === "string" ? src.customBgEnd : def.customBgEnd,
    customAccent: typeof src.customAccent === "string" ? src.customAccent : def.customAccent,
    visualizerStyle: vizIds.has(src.visualizerStyle) ? src.visualizerStyle : def.visualizerStyle,
    visualizerPalette: palIds.has(src.visualizerPalette) ? src.visualizerPalette : def.visualizerPalette,
    visualizerEnabled: src.visualizerEnabled !== undefined ? Boolean(src.visualizerEnabled) : def.visualizerEnabled,
    edgeGlow: {
      enabled: eg.enabled !== undefined ? Boolean(eg.enabled) : def.edgeGlow.enabled,
      triggerMode: trigIds.has(eg.triggerMode) ? eg.triggerMode : def.edgeGlow.triggerMode,
      colorTheme: edgeColIds.has(eg.colorTheme) ? eg.colorTheme : def.edgeGlow.colorTheme,
      customColor: typeof eg.customColor === "string" ? eg.customColor : def.edgeGlow.customColor,
      secondaryColor: typeof eg.secondaryColor === "string" ? eg.secondaryColor : def.edgeGlow.secondaryColor,
      thicknessDp: clampNum(eg.thicknessDp, 1, 10, def.edgeGlow.thicknessDp),
      cornerRadiusDp: clampNum(eg.cornerRadiusDp, 0, 48, def.edgeGlow.cornerRadiusDp),
      glowSpreadDp: clampNum(eg.glowSpreadDp, 0, 32, def.edgeGlow.glowSpreadDp),
      opacity: clampNum(eg.opacity, 0.1, 1.0, def.edgeGlow.opacity),
      beatSensitivity: clampNum(eg.beatSensitivity, 0.5, 2.5, def.edgeGlow.beatSensitivity),
      multiMonitor: eg.multiMonitor !== undefined ? Boolean(eg.multiMonitor) : def.edgeGlow.multiMonitor
    },
    launchAtStartup: Boolean(src.launchAtStartup),
    minimizeToTray: src.minimizeToTray !== undefined ? Boolean(src.minimizeToTray) : def.minimizeToTray,
    pauseWhenIdle: src.pauseWhenIdle !== undefined ? Boolean(src.pauseWhenIdle) : def.pauseWhenIdle,
    apoIntegration: src.apoIntegration !== undefined ? Boolean(src.apoIntegration) : def.apoIntegration,
    uiSoundsEnabled: src.uiSoundsEnabled !== undefined ? Boolean(src.uiSoundsEnabled) : def.uiSoundsEnabled,
    selectedDeviceId: typeof src.selectedDeviceId === "string" ? src.selectedDeviceId : "",
    renderDeviceId: typeof src.renderDeviceId === "string" ? src.renderDeviceId : "",
    perAppRules: src.perAppRules && typeof src.perAppRules === "object" ? src.perAppRules : {},
    deviceProfileMemory: src.deviceProfileMemory && typeof src.deviceProfileMemory === "object" ? src.deviceProfileMemory : {},
    globalHotkeys: {
      enabled: src.globalHotkeys?.enabled !== undefined ? Boolean(src.globalHotkeys.enabled) : true,
      toggleBypass: typeof src.globalHotkeys?.toggleBypass === "string" ? src.globalHotkeys.toggleBypass : def.globalHotkeys.toggleBypass,
      toggleSurround: typeof src.globalHotkeys?.toggleSurround === "string" ? src.globalHotkeys.toggleSurround : def.globalHotkeys.toggleSurround,
      toggleNightMode: typeof src.globalHotkeys?.toggleNightMode === "string" ? src.globalHotkeys.toggleNightMode : def.globalHotkeys.toggleNightMode,
      cyclePreset: typeof src.globalHotkeys?.cyclePreset === "string" ? src.globalHotkeys.cyclePreset : def.globalHotkeys.cyclePreset
    }
  };
}

function clampNum(val, min, max, fallback) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, n));
}
