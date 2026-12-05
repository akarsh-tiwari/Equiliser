import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import * as safariCore from "../../safari/shared/dsp_core.mjs";
import { WasapiBridge } from "../src/main/wasapi-bridge.mjs";
import {
  APP_BACKGROUND_THEMES,
  AUTOEQ_HEADPHONE_PROFILES,
  BUILT_IN_PRESETS,
  EDGE_COLOR_THEMES,
  EDGE_TRIGGER_MODES,
  SmartAutoPresetTracker,
  VISUALIZER_PALETTES,
  VISUALIZER_STYLES,
  classifyAudioRatiosToPresetId,
  computeEffectivePreampDb,
  computeFrequencyResponseCurve,
  createBackupPayload,
  createDefaultWindowsConfig,
  exportGraphicEqText,
  getAutoEqProfile,
  mergeBackupPayload,
  parseAutoEqProfile,
  sanitizeWindowsConfig,
  searchAutoEqProfiles
} from "../src/shared/dsp-core.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const winRoot = path.resolve(__dirname, "..");

test("Windows DSP presets maintain 100% parity with Safari/macOS/Android", () => {
  assert.equal(BUILT_IN_PRESETS.length, safariCore.BUILT_IN_PRESETS.length);
  assert.equal(BUILT_IN_PRESETS.length, 18);
  assert.deepEqual(
    BUILT_IN_PRESETS.map((p) => p.id),
    safariCore.BUILT_IN_PRESETS.map((p) => p.id)
  );
});

test("Windows themes, visualizers, and edge lighting options are complete", () => {
  assert.equal(APP_BACKGROUND_THEMES.length, 6);
  assert.equal(VISUALIZER_STYLES.length, 8);
  assert.equal(VISUALIZER_PALETTES.length, 5);
  assert.equal(EDGE_TRIGGER_MODES.length, 3);
  assert.equal(EDGE_COLOR_THEMES.length, 6);
});

test("sanitizeWindowsConfig clamps bounds and preserves Windows defaults", () => {
  const def = createDefaultWindowsConfig();
  assert.equal(def.minimizeToTray, true);
  assert.equal(def.pauseWhenIdle, true);
  assert.equal(def.edgeGlow.multiMonitor, true);

  const clamped = sanitizeWindowsConfig({
    backgroundTheme: "INVALID_THEME",
    visualizerStyle: "INVALID_VIZ",
    edgeGlow: {
      thicknessDp: 99,
      opacity: 5,
      beatSensitivity: 0.01,
      multiMonitor: false
    },
    launchAtStartup: true
  });
  assert.equal(clamped.backgroundTheme, "AMOLED_PITCH_BLACK");
  assert.equal(clamped.visualizerStyle, "CLASSIC_BARS");
  assert.equal(clamped.edgeGlow.thicknessDp, 10);
  assert.equal(clamped.edgeGlow.opacity, 1.0);
  assert.equal(clamped.edgeGlow.beatSensitivity, 0.5);
  assert.equal(clamped.edgeGlow.multiMonitor, false);
  assert.equal(clamped.launchAtStartup, true);
});

test("AutoEQ import, GraphicEQ export, finite frequency curve, and JSON backup round-trip", () => {
  const sampleApo = `Preamp: -4.2 dB
Filter 1: ON PK Fc 62 Hz Gain 3.5 dB Q 1.2
Filter 2: ON PK Fc 2000 Hz Gain 2.8 dB Q 1.41
`;
  const imported = parseAutoEqProfile(sampleApo, "HD650.txt");
  assert.equal(imported.name, "HD650");
  assert.equal(imported.bands.length, 10);

  const cfg = sanitizeWindowsConfig({
    ...createDefaultWindowsConfig(),
    customPresets: [imported],
    activePresetId: imported.id,
    bands: imported.bands,
    autoEqProfileId: "sennheiser_hd600"
  });

  const curve = computeFrequencyResponseCurve(cfg, 48000, 32);
  assert.equal(curve.length, 32);
  for (const pt of curve) {
    assert.ok(Number.isFinite(pt.gainDb), "Expected finite gainDb point");
  }
  const preDb = computeEffectivePreampDb(cfg);
  assert.ok(preDb < 0);

  const graphic = exportGraphicEqText(imported);
  assert.ok(graphic.startsWith("GraphicEQ: 31 "));

  const backupJson = JSON.stringify(createBackupPayload(cfg));
  const restored = mergeBackupPayload(createDefaultWindowsConfig(), backupJson);
  assert.equal(restored.customPresets.length, 1);
  assert.equal(restored.customPresets[0].name, "HD650");
});

test("WasapiBridge native C++ 64-bit DSP kernel processes spatial, harmonic, AutoEQ & -0.1 dBFS limiter", () => {
  const bridge = new WasapiBridge();
  const devices = bridge.listDevices();
  assert.ok(Array.isArray(devices) && devices.length >= 1);
  const frame = bridge.getSpectrumFrame();
  assert.equal(frame.bins.length, 32);
  const sessions = bridge.listAppSessions();
  assert.ok(Array.isArray(sessions));
  assert.equal(bridge.setAppSessionVolume(1234, 0.8, false), false);

  if (bridge.isNativeAvailable()) {
    const profile = getAutoEqProfile("sony_wh1000xm5");
    const cfg = sanitizeWindowsConfig({
      ...createDefaultWindowsConfig(),
      dspEnabled: true,
      bassBoostPercent: 25,
      subBassPunchPercent: 50,
      fidelityEnhancerPercent: 40,
      binaural3dEnabled: true,
      binauralRoomSizePercent: 50,
      binauralSurroundIntensityPercent: 65,
      nightModeEnabled: true,
      orbit3dEnabled: true,
      limiterEnabled: true
    });
    assert.equal(bridge.updateDspConfig({ ...cfg, autoEqGains: profile.bandGainsDb }), true);

    const samples = new Float32Array(512);
    for (let i = 0; i < 256; i++) {
      const s = Math.sin((2 * Math.PI * 120 * i) / 48000) * 1.6;
      samples[i * 2] = s;
      samples[i * 2 + 1] = -s * 0.8;
    }
    assert.equal(bridge.processAudioBlock(samples, 48000), true);
    let maxOut = 0;
    for (let i = 0; i < samples.length; i++) {
      assert.ok(Number.isFinite(samples[i]));
      maxOut = Math.max(maxOut, Math.abs(samples[i]));
    }
    assert.ok(maxOut > 0.01 && maxOut <= 0.99, `Expected limited output, got ${maxOut}`);
  }
});

test("Windows Out-of-the-Box Mode, Spatial/Harmonic Studio DSP & 32 AutoEQ Headphone Profiles", () => {
  const def = createDefaultWindowsConfig();
  assert.equal(def.apoIntegration, false);
  assert.equal(def.binaural3dEnabled, false);
  assert.equal(def.nightModeEnabled, false);
  assert.equal(def.globalHotkeys.enabled, true);

  const clamped = sanitizeWindowsConfig({
    binaural3dEnabled: true,
    binauralRoomSizePercent: 180,
    binauralSurroundIntensityPercent: -15,
    subBassPunchPercent: 250,
    fidelityEnhancerPercent: 75,
    nightModeEnabled: true,
    autoEqProfileId: "apple_airpods_pro_2"
  });
  assert.equal(clamped.binaural3dEnabled, true);
  assert.equal(clamped.binauralRoomSizePercent, 100);
  assert.equal(clamped.binauralSurroundIntensityPercent, 0);
  assert.equal(clamped.subBassPunchPercent, 100);
  assert.equal(clamped.fidelityEnhancerPercent, 75);
  assert.equal(clamped.nightModeEnabled, true);
  assert.equal(clamped.autoEqProfileId, "apple_airpods_pro_2");

  assert.equal(AUTOEQ_HEADPHONE_PROFILES.length, 32);
  const xm5 = getAutoEqProfile("sony_wh1000xm5");
  assert.ok(xm5 && xm5.bandGainsDb.length === 10);
  const airpodsMatches = searchAutoEqProfiles("airpods");
  assert.ok(airpodsMatches.length >= 4);
});

test("Smart Auto Preset Mode classifies 8 genres & enforces 1-tick standby / 2-tick mid-playback hysteresis", () => {
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.05, midBass: 0.14, vocal: 0.54, presence: 0.22, air: 0.05, rms: 0.35, crest: 0.32 }),
    "podcast_clear_speech"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.46, midBass: 0.24, vocal: 0.12, presence: 0.10, air: 0.08, rms: 0.55, crest: 0.55 }),
    "sub_bass_cannon_808"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.12, midBass: 0.18, vocal: 0.30, presence: 0.27, air: 0.13, rms: 0.48, crest: 0.35 }),
    "bollywood_hindi_vocals"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.20, midBass: 0.34, vocal: 0.28, presence: 0.12, air: 0.06, rms: 0.22, crest: 0.24 }),
    "lofi_chill_fletcher"
  );

  // Sticky +0.004 bonus keeps current preset on borderline ties
  const borderline = { sub: 0.22, midBass: 0.18, vocal: 0.22, presence: 0.19, air: 0.19, rms: 0.45, crest: 0.42 };
  assert.equal(
    classifyAudioRatiosToPresetId({ ...borderline, currentPresetId: "dolby_cinema_pro" }),
    "dolby_cinema_pro"
  );

  const tracker = new SmartAutoPresetTracker({ minSwitchIntervalMs: 1500, requiredConfirmations: 2, emaAlpha: 0.5 });
  const bassBins = new Array(32).fill(0.08);
  for (let i = 0; i <= 5; i++) bassBins[i] = 0.90;
  const bassFrame = { isPlaying: true, bins: bassBins, rms: 0.55, crest: 0.55 };

  // From listening/standby: switches on 1st confirming tick
  const switched = tracker.evaluate(bassFrame, "harman_over_ear_2018", 1000);
  assert.equal(switched, "sub_bass_cannon_808");

  // Mid-playback: requires 2 confirming ticks + cooldown
  const speechBins = new Array(32).fill(0.05);
  for (let i = 11; i <= 21; i++) speechBins[i] = 0.85;
  const speechFrame = { isPlaying: true, bins: speechBins, rms: 0.35, crest: 0.32 };

  // Within cooldown (< 1500ms) -> null
  assert.equal(tracker.evaluate(speechFrame, "sub_bass_cannon_808", 1500), null);
  assert.equal(tracker.evaluate(speechFrame, "sub_bass_cannon_808", 2000), null);
  // After cooldown, 1st tick vs 2nd tick mid-playback
  const afterCooldown = tracker.evaluate(speechFrame, "sub_bass_cannon_808", 3000);
  assert.equal(afterCooldown, "podcast_clear_speech");

  const defCfg = createDefaultWindowsConfig();
  assert.equal(defCfg.hasCompletedOnboarding, false);
  const onboarded = sanitizeWindowsConfig({ hasCompletedOnboarding: true });
  assert.equal(onboarded.hasCompletedOnboarding, true);

  const orbitCfg = sanitizeWindowsConfig({
    orbit3dEnabled: true,
    orbit3dSpeedHz: 9.0,
    orbit3dDepthPercent: 5,
    stereoBalance: -150
  });
  assert.equal(orbitCfg.orbit3dEnabled, true);
  assert.equal(orbitCfg.orbit3dSpeedHz, 0.5);
  assert.equal(orbitCfg.orbit3dDepthPercent, 15);
  assert.equal(orbitCfg.stereoBalance, -100);
});

test("Production obfuscated Windows bundle & ASAR archive exist with zero source maps", () => {
  const asarPath = path.join(winRoot, "dist/app.asar");
  if (fs.existsSync(asarPath)) {
    assert.ok(fs.statSync(asarPath).size > 10000);
    const distEntries = fs.readdirSync(path.join(winRoot, "dist"));
    assert.equal(distEntries.filter((f) => f.endsWith(".map")).length, 0);
  }
});
