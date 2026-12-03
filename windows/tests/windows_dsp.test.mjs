import assert from "node:assert/strict";
import test from "node:test";
import * as safariCore from "../../safari/shared/dsp_core.mjs";
import { WasapiBridge } from "../src/main/wasapi-bridge.mjs";
import {
  APP_BACKGROUND_THEMES,
  BUILT_IN_PRESETS,
  EDGE_COLOR_THEMES,
  EDGE_TRIGGER_MODES,
  VISUALIZER_PALETTES,
  VISUALIZER_STYLES,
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
