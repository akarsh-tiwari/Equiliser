import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

import {
  BUILT_IN_PRESETS,
  BACKGROUND_THEMES,
  ISO_FREQUENCIES,
  defaultConfig,
  resolveThemePalette,
  compositeResponseCurve,
  effectivePreampDb,
  parseAutoEqText,
  exportGraphicEqText,
  createBackupPayload,
  mergeBackupPayload
} from "../shared/dsp_core.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "../..");

test("17 Built-in Presets include M4 MacBook Air Studio & match 10 ISO bands within [-12, +12] dB", () => {
  assert.equal(BUILT_IN_PRESETS.length, 17);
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

test("Safari Extension Manifest V3 and assets are valid and self-contained", () => {
  const extDir = path.join(repoRoot, "safari/extension");
  const manifest = JSON.parse(fs.readFileSync(path.join(extDir, "manifest.json"), "utf8"));
  assert.equal(manifest.manifest_version, 3);
  assert.equal(manifest.version, "2.3.0");
  assert.ok(manifest.browser_specific_settings?.safari?.strict_min_version);
  for (const relFile of ["background.js", "content_dsp.js", "popup.html", "popup.css", "popup.js", "dsp_core.mjs"]) {
    assert.ok(fs.existsSync(path.join(extDir, relFile)), `Missing Safari extension file: ${relFile}`);
  }
});
