import assert from "node:assert/strict";
import test from "node:test";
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

test("AutoEQ import, GraphicEQ export, frequency curve, and JSON backup round-trip", () => {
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
    bands: imported.bands
  });

  const curve = computeFrequencyResponseCurve(cfg, 48000, 32);
  assert.equal(curve.length, 32);

  const graphic = exportGraphicEqText(imported);
  assert.ok(graphic.startsWith("GraphicEQ: 31 "));

  const backupJson = JSON.stringify(createBackupPayload(cfg));
  const restored = mergeBackupPayload(createDefaultWindowsConfig(), backupJson);
  assert.equal(restored.customPresets.length, 1);
  assert.equal(restored.customPresets[0].name, "HD650");
});

test("WasapiBridge degrades gracefully when native addon is not built", () => {
  const bridge = new WasapiBridge();
  const devices = bridge.listDevices();
  assert.ok(Array.isArray(devices) && devices.length >= 1);
  const frame = bridge.getSpectrumFrame();
  assert.equal(frame.bins.length, 32);
  assert.equal(frame.isPlaying, false);
  const sessions = bridge.listAppSessions();
  assert.ok(Array.isArray(sessions));
  assert.equal(bridge.setAppSessionVolume(1234, 0.8, false), false);
});

test("Windows Out-of-the-Box Mode, Boom 3D Pro DSP & AutoEQ Headphone Profiles", () => {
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

  assert.ok(AUTOEQ_HEADPHONE_PROFILES.length >= 15);
  const xm5 = getAutoEqProfile("sony_wh1000xm5");
  assert.ok(xm5 && xm5.bandGainsDb.length === 10);
  const airpodsMatches = searchAutoEqProfiles("airpods");
  assert.ok(airpodsMatches.length >= 2);
});

test("Smart Auto Preset Mode classifies audio genres & enforces streak/cooldown hysteresis", () => {
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.10, midBass: 0.16, vocal: 0.42, presence: 0.21, air: 0.11, punch: 0.02, rms: 0.22 }),
    "podcast_clear_speech"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.36, midBass: 0.24, vocal: 0.17, presence: 0.12, air: 0.11, punch: 0.07, rms: 0.34 }),
    "sub_bass_cannon_808"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.29, midBass: 0.23, vocal: 0.16, presence: 0.14, air: 0.18, punch: 0.07, rms: 0.36 }),
    "punchy_club_edm"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.17, midBass: 0.23, vocal: 0.21, presence: 0.23, air: 0.16, punch: 0.05, rms: 0.33 }),
    "rock_metal_clarity"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.12, midBass: 0.18, vocal: 0.30, presence: 0.19, air: 0.21, punch: 0.02, rms: 0.24 }),
    "acoustic_ghazal_unplugged"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.26, midBass: 0.28, vocal: 0.23, presence: 0.13, air: 0.10, punch: 0.03, rms: 0.16 }),
    "lofi_chill_fletcher"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.21, midBass: 0.22, vocal: 0.30, presence: 0.15, air: 0.12, punch: 0.05, rms: 0.29 }),
    "bollywood_hindi_vocals"
  );

  const tracker = new SmartAutoPresetTracker({ minSwitchIntervalMs: 3500, requiredConfirmations: 4, emaAlpha: 0.5 });
  // Build a heavy 808 sub-bass spectrum frame
  const bassBins = new Array(32).fill(0.08);
  for (let i = 0; i <= 5; i++) bassBins[i] = 0.88;
  const bassFrame = { isPlaying: true, bins: bassBins };

  for (let step = 0; step < 3; step++) {
    assert.equal(tracker.evaluate(bassFrame, "harman_over_ear_2018", 1000 + step * 100), null);
  }
  const switched = tracker.evaluate(bassFrame, "harman_over_ear_2018", 1400);
  assert.equal(switched, "sub_bass_cannon_808");

  // Cooldown prevents immediate flip within 3500ms even if speech plays
  const speechBins = new Array(32).fill(0.05);
  for (let i = 11; i <= 21; i++) speechBins[i] = 0.82;
  const speechFrame = { isPlaying: true, bins: speechBins };
  for (let step = 0; step < 6; step++) {
    assert.equal(tracker.evaluate(speechFrame, "sub_bass_cannon_808", 2000 + step * 100), null);
  }
  // Once past 1400 + 3500 = 4900ms cooldown, switches cleanly to podcast_clear_speech
  const afterCooldown = tracker.evaluate(speechFrame, "sub_bass_cannon_808", 5500);
  assert.equal(afterCooldown, "podcast_clear_speech");

  // Orbit 3D & Balance sanitization check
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
