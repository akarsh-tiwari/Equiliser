import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

import {
  BUILT_IN_PRESETS,
  AUTOEQ_HEADPHONE_PROFILES,
  BACKGROUND_THEMES,
  ISO_FREQUENCIES,
  defaultConfig,
  sanitizeConfig,
  searchAutoEqProfiles,
  resolveThemePalette,
  compositeResponseCurve,
  effectivePreampDb,
  parseAutoEqText,
  exportGraphicEqText,
  createBackupPayload,
  mergeBackupPayload,
  extractPreEqFeaturesFromPcm,
  classifyAudioRatiosToPresetId,
  SmartAutoPresetTracker
} from "../shared/dsp_core.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "../..");

test("18 Built-in Presets include M4 MacBook Air Studio & Call Clarity within [-12, +12] dB", () => {
  assert.equal(BUILT_IN_PRESETS.length, 18);
  assert.equal(BUILT_IN_PRESETS[0].id, "m4_air_speakers_master");

  const ids = new Set();
  for (const preset of BUILT_IN_PRESETS) {
    assert.ok(!ids.has(preset.id), `Duplicate preset id: ${preset.id}`);
    ids.add(preset.id);
    assert.equal(preset.bands.length, 10);
    preset.bands.forEach((b, idx) => {
      assert.equal(b.frequencyHz, ISO_FREQUENCIES[idx]);
      assert.ok(b.gainDb >= -12 && b.gainDb <= 12);
      assert.ok(b.qFactor >= 0.5 && b.qFactor <= 4.0);
    });
  }
});

test("32 AutoEQ Headphone Calibration profiles apply in series with headroom compensation", () => {
  assert.equal(AUTOEQ_HEADPHONE_PROFILES.length, 32);
  const sony = searchAutoEqProfiles("Sony XM5");
  assert.ok(sony.length >= 2);

  const flat = BUILT_IN_PRESETS.find((p) => p.id === "studio_flat");
  const curveWithAutoEq = compositeResponseCurve(flat.bands, 0, 120, 48000, "sennheiser_hd600");
  const maxAutoDb = Math.max(...curveWithAutoEq.map((pt) => pt.gainDb));
  assert.ok(maxAutoDb > 4.0);

  const preDb = effectivePreampDb(0, true, flat.bands, 0, "sennheiser_hd600");
  assert.ok(preDb + maxAutoDb <= 0.05);
});

test("Sanitize config preserves spatial, harmonic, 8D orbit, Night Mode, and site memory fields", () => {
  const cfg = sanitizeConfig({
    orbit3dEnabled: true,
    orbit3dSpeedHz: 0.28,
    orbit3dDepthPercent: 75,
    stereoBalance: -25,
    binaural3dEnabled: true,
    binauralRoomSizePercent: 55,
    binauralSurroundIntensityPercent: 70,
    subBassPunchPercent: 45,
    fidelityEnhancerPercent: 35,
    nightModeEnabled: true,
    autoEqProfileId: "apple_airpods_pro_2",
    siteProfileMemory: { "music.apple.com": { activePresetId: "harman_over_ear_2018" } }
  });
  assert.equal(cfg.orbit3dEnabled, true);
  assert.equal(cfg.orbit3dSpeedHz, 0.28);
  assert.equal(cfg.stereoBalance, -25);
  assert.equal(cfg.binaural3dEnabled, true);
  assert.equal(cfg.subBassPunchPercent, 45);
  assert.equal(cfg.fidelityEnhancerPercent, 35);
  assert.equal(cfg.nightModeEnabled, true);
  assert.equal(cfg.autoEqProfileId, "apple_airpods_pro_2");
  assert.equal(cfg.siteProfileMemory["music.apple.com"].activePresetId, "harman_over_ear_2018");
});

test("RBJ Biquad response & Auto-Preamp headroom keep net output peak <= 0.0 dBFS", () => {
  const flat = BUILT_IN_PRESETS.find((p) => p.id === "studio_flat");
  const flatCurve = compositeResponseCurve(flat.bands, 0, 120);
  for (const pt of flatCurve) {
    assert.ok(Math.abs(pt.gainDb) < 1e-6);
  }

  for (const preset of BUILT_IN_PRESETS) {
    const preDb = effectivePreampDb(preset.preampDb, true, preset.bands, preset.bassBoostPercent);
    const curve = compositeResponseCurve(preset.bands, preset.bassBoostPercent, 140);
    const maxCurveDb = Math.max(...curve.map((c) => c.gainDb));
    assert.ok(preDb + maxCurveDb <= 0.05, `Preset ${preset.id} exceeded 0 dBFS ceiling`);
  }
});

test("AutoEQ parser handles GraphicEQ and EqualizerAPO Parametric PK/LSC/HSC formats", () => {
  const graphicRaw = "GraphicEQ: 31 4.5; 62 3.2; 125 -1.4; 250 -2.0; 500 0.0; 1000 1.2; 2000 2.8; 4000 3.0; 8000 1.0; 16000 2.0";
  const parsedGraphic = parseAutoEqText(graphicRaw, "HD650_AutoEQ.txt");
  assert.equal(parsedGraphic.name, "HD650_AutoEQ");
  assert.equal(parsedGraphic.bands.length, 10);
  assert.ok(Math.abs(parsedGraphic.bands[0].gainDb - 4.5) <= 0.2);

  const exported = exportGraphicEqText(parsedGraphic);
  assert.ok(exported.startsWith("GraphicEQ: 31 "));

  const apoRaw = [
    "Preamp: -4.2 dB",
    "Filter 1: ON LSC Fc 80 Hz Gain 4.0 dB Q 0.71",
    "Filter 2: ON PK Fc 250 Hz Gain -2.5 dB Q 1.60",
    "Filter 3: ON PK Fc 3000 Hz Gain 3.1 dB Q 1.30",
    "Filter 4: ON HSC Fc 10000 Hz Gain 2.0 dB Q 0.71"
  ].join("\n");
  const parsedApo = parseAutoEqText(apoRaw, "AirPods_Max_APO.txt");
  assert.equal(parsedApo.bands.length, 10);
  assert.ok(parsedApo.bands[0].gainDb > 1.5);
  assert.ok(parsedApo.bands[3].gainDb < -1.0);
});

test("Cross-platform Android <-> Mac <-> Safari JSON backup round-trip", () => {
  const cfg = defaultConfig();
  cfg.customPresets.push({
    id: "custom_m4test01",
    name: "M4 Air Late Night",
    subtitle: "Custom curve",
    category: "Custom",
    isBuiltIn: false,
    bands: cfg.bands,
    preampDb: 0,
    autoPreamp: true,
    bassBoostPercent: 12,
    virtualizerPercent: 20,
    limiterEnabled: true,
    stageMode: "DUAL_PRE_POST"
  });
  const backupJson = JSON.stringify(createBackupPayload(cfg));
  const restored = mergeBackupPayload(defaultConfig(), backupJson);
  assert.equal(restored.customPresets.length, 1);
  assert.equal(restored.customPresets[0].id, "custom_m4test01");
  assert.equal(restored.permanentBackgroundMode, true);
  assert.equal(restored.ultraLowBatteryMode, true);
});

test("6 Custom Background Themes & adaptive palette resolution work across dark, light, and custom modes", () => {
  assert.equal(BACKGROUND_THEMES.length, 6);
  const amoled = resolveThemePalette({ backgroundTheme: "AMOLED_PITCH_BLACK" });
  assert.equal(amoled.bgTop, "#000000");
  assert.equal(amoled.isLight, false);

  const silver = resolveThemePalette({ backgroundTheme: "MINIMALIST_LIGHT_SILVER" });
  assert.equal(silver.isLight, true);

  const customSolid = resolveThemePalette({
    backgroundTheme: "CUSTOM_GRADIENT",
    customBackgroundPrimaryArgb: 0xff112233,
    customBackgroundSecondaryArgb: 0xff445566,
    customBackgroundSolidOnly: true,
    customThemeAccentArgb: 0xffff2e93
  });
  assert.equal(customSolid.bgTop, "#112233");
  assert.equal(customSolid.bgBottom, "#112233");
  assert.equal(customSolid.accent, "#ff2e93");
});

test("Safari Extension Manifest V3 and obfuscated bundles are valid with zero source maps", () => {
  const extDir = path.join(repoRoot, "safari/extension");
  const manifest = JSON.parse(fs.readFileSync(path.join(extDir, "manifest.json"), "utf8"));
  assert.equal(manifest.manifest_version, 3);
  assert.equal(manifest.version, "2.3.0");
  assert.ok(manifest.browser_specific_settings?.safari?.strict_min_version);

  const jsFiles = ["background.js", "content_dsp.js", "popup.js", "dsp_core.mjs"];
  for (const relFile of [...jsFiles, "popup.html", "popup.css"]) {
    const full = path.join(extDir, relFile);
    assert.ok(fs.existsSync(full), `Missing Safari extension file: ${relFile}`);
  }
  for (const jf of jsFiles) {
    const full = path.join(extDir, jf);
    execFileSync(process.execPath, ["--check", full], { stdio: "pipe" });
    const src = fs.readFileSync(full, "utf8");
    assert.ok(!src.includes("sourceMappingURL"), `Unexpected sourceMappingURL in ${jf}`);
  }
  const mapEntries = fs.readdirSync(extDir).filter((n) => n.endsWith(".map"));
  assert.equal(mapEntries.length, 0);
});

test("Pre-EQ 5-band feature extractor (<105 Hz 2-pole LP) & 8-genre Smart Auto classifier", () => {
  // Silence returns inactive
  const silence = new Float32Array(1024);
  const silentFeat = extractPreEqFeaturesFromPcm(silence, 48000);
  assert.equal(silentFeat.isActive, false);

  // Pure 55 Hz sine wave should isolate into sub-bass (<105 Hz)
  const subPcm = new Float32Array(1024);
  for (let i = 0; i < 1024; i++) {
    subPcm[i] = 0.25 * Math.sin((2 * Math.PI * 55 * i) / 48000);
  }
  const subFeat = extractPreEqFeaturesFromPcm(subPcm, 48000);
  assert.equal(subFeat.isActive, true);
  assert.ok(subFeat.sub > 0.75, `Expected sub > 0.75, got ${subFeat.sub}`);

  // Pure 1000 Hz sine wave should isolate into vocal band (310-2400 Hz)
  const vocPcm = new Float32Array(1024);
  for (let i = 0; i < 1024; i++) {
    vocPcm[i] = 0.2 * Math.sin((2 * Math.PI * 1000 * i) / 48000);
  }
  const vocFeat = extractPreEqFeaturesFromPcm(vocPcm, 48000);
  assert.equal(vocFeat.isActive, true);
  assert.ok(vocFeat.vocal > 0.85, `Expected vocal > 0.85, got ${vocFeat.vocal}`);

  // Verify all 8 genre prototypes classify to themselves
  const expectedGenres = [
    ["sub_bass_cannon_808",       { sub: 0.46, midBass: 0.24, vocal: 0.12, presence: 0.10, air: 0.08, rms: 0.55, crest: 0.55 }],
    ["punchy_club_edm",           { sub: 0.32, midBass: 0.20, vocal: 0.14, presence: 0.16, air: 0.18, rms: 0.60, crest: 0.50 }],
    ["rock_metal_clarity",        { sub: 0.10, midBass: 0.22, vocal: 0.20, presence: 0.30, air: 0.18, rms: 0.62, crest: 0.48 }],
    ["podcast_clear_speech",      { sub: 0.05, midBass: 0.14, vocal: 0.54, presence: 0.22, air: 0.05, rms: 0.35, crest: 0.32 }],
    ["acoustic_ghazal_unplugged", { sub: 0.06, midBass: 0.15, vocal: 0.26, presence: 0.24, air: 0.29, rms: 0.34, crest: 0.30 }],
    ["bollywood_hindi_vocals",    { sub: 0.12, midBass: 0.18, vocal: 0.30, presence: 0.27, air: 0.13, rms: 0.48, crest: 0.35 }],
    ["lofi_chill_fletcher",       { sub: 0.20, midBass: 0.34, vocal: 0.28, presence: 0.12, air: 0.06, rms: 0.22, crest: 0.24 }],
    ["dolby_cinema_pro",          { sub: 0.22, midBass: 0.18, vocal: 0.22, presence: 0.19, air: 0.19, rms: 0.45, crest: 0.42 }]
  ];
  for (const [id, vec] of expectedGenres) {
    assert.equal(classifyAudioRatiosToPresetId(vec), id);
  }

  // SmartAutoPresetTracker: 1 tick from standby, 2 ticks mid-playback
  const tracker = new SmartAutoPresetTracker();
  const edmVec = { isActive: true, sub: 0.32, midBass: 0.20, vocal: 0.14, presence: 0.16, air: 0.18, rms: 0.60, crest: 0.50 };
  assert.equal(tracker.evaluate(edmVec, "m4_air_speakers_master"), "punchy_club_edm");

  // Mid-playback switch requires 2 confirming ticks (never switches on tick1)
  const podVec = { isActive: true, sub: 0.05, midBass: 0.14, vocal: 0.54, presence: 0.22, air: 0.05, rms: 0.35, crest: 0.32 };
  const tick1 = tracker.evaluate(podVec, "punchy_club_edm");
  const ticks = [
    tracker.evaluate(podVec, "punchy_club_edm"),
    tracker.evaluate(podVec, "punchy_club_edm"),
    tracker.evaluate(podVec, "punchy_club_edm")
  ];
  assert.equal(tick1, null);
  assert.ok(ticks.includes("podcast_clear_speech"), `Expected podcast_clear_speech in ${JSON.stringify(ticks)}`);
});

test("First-launch Quick Guide & hasCompletedOnboarding persistence in popup and studio", () => {
  const def = defaultConfig();
  assert.equal(def.hasCompletedOnboarding, false);
  assert.equal(sanitizeConfig({ hasCompletedOnboarding: true }).hasCompletedOnboarding, true);
  assert.equal(sanitizeConfig({}).hasCompletedOnboarding, false);

  const popupHtml = fs.readFileSync(path.join(repoRoot, "safari/extension/popup.html"), "utf8");
  const studioHtml = fs.readFileSync(path.join(repoRoot, "safari/studio/index.html"), "utf8");
  for (const html of [popupHtml, studioHtml]) {
    assert.ok(html.includes("quickGuideBtn"), "Missing ? Quick Guide button");
    assert.ok(html.includes("quickGuideModal"), "Missing Quick Guide modal");
    assert.ok(html.includes("100% Local Privacy"), "Missing privacy guarantee in Quick Guide");
  }
});
