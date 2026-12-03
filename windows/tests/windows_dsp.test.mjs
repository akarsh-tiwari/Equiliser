import assert from "node:assert/strict";
import test from "node:test";
import * as safariCore from "../../safari/shared/dsp_core.mjs";
import { WasapiBridge } from "../src/main/wasapi-bridge.mjs";
import {
  APP_BACKGROUND_THEMES,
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
  mergeBackupPayload,
  parseAutoEqProfile,
  sanitizeWindowsConfig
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
});

test("Smart Auto Preset Mode classifies audio genres & enforces streak/cooldown hysteresis", () => {
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.08, midBass: 0.14, vocal: 0.54, presence: 0.14, air: 0.10, rms: 0.22 }),
    "podcast_clear_speech"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.42, midBass: 0.22, vocal: 0.16, presence: 0.10, air: 0.10, rms: 0.35 }),
    "sub_bass_cannon_808"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.26, midBass: 0.24, vocal: 0.18, presence: 0.14, air: 0.18, rms: 0.30 }),
    "punchy_club_edm"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.12, midBass: 0.16, vocal: 0.34, presence: 0.16, air: 0.22, rms: 0.24 }),
    "acoustic_ghazal_unplugged"
  );
  assert.equal(
    classifyAudioRatiosToPresetId({ sub: 0.16, midBass: 0.18, vocal: 0.36, presence: 0.16, air: 0.14, rms: 0.26 }),
    "bollywood_hindi_vocals"
  );

  const tracker = new SmartAutoPresetTracker({ minSwitchIntervalMs: 4000, requiredConfirmations: 4, emaAlpha: 0.5 });
  // Build a heavy 808 sub-bass spectrum frame
  const bassBins = new Array(32).fill(0.08);
  for (let i = 0; i <= 5; i++) bassBins[i] = 0.85;
  const bassFrame = { isPlaying: true, bins: bassBins };

  let switched = null;
  for (let step = 0; step < 3; step++) {
    assert.equal(tracker.evaluate(bassFrame, "harman_over_ear_2018", 1000 + step * 100), null);
  }
  switched = tracker.evaluate(bassFrame, "harman_over_ear_2018", 1400);
  assert.equal(switched, "sub_bass_cannon_808");

  // Cooldown prevents immediate flip within 4000ms even if speech plays
  const speechBins = new Array(32).fill(0.05);
  for (let i = 11; i <= 21; i++) speechBins[i] = 0.80;
  const speechFrame = { isPlaying: true, bins: speechBins };
  for (let step = 0; step < 6; step++) {
    assert.equal(tracker.evaluate(speechFrame, "sub_bass_cannon_808", 2000 + step * 100), null);
  }
  // Once past 1400 + 4000 = 5400ms cooldown, switches cleanly to podcast_clear_speech
  const afterCooldown = tracker.evaluate(speechFrame, "sub_bass_cannon_808", 6000);
  assert.equal(afterCooldown, "podcast_clear_speech");
});
