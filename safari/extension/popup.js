import {
  BUILT_IN_PRESETS,
  BACKGROUND_THEMES,
  ISO_SHORT_LABELS,
  ISO_FULL_LABELS,
  defaultConfig,
  sanitizeConfig,
  resolveThemePalette,
  compositeResponseCurve,
  effectivePreampDb,
  parseAutoEqText,
  createBackupPayload,
  mergeBackupPayload
} from "./dsp_core.mjs";

const api = typeof browser !== "undefined" ? browser : (typeof chrome !== "undefined" ? chrome : null);

let state = defaultConfig();
let selectedBandIndex = 1;
let liveBins = new Array(32).fill(0);

const els = {
  powerBtn: document.getElementById("powerBtn"),
  statusPill: document.getElementById("statusPill"),
  subtitle: document.getElementById("activePresetSubtitle"),
  presetSelect: document.getElementById("presetSelect"),
  themeSelect: document.getElementById("themeSelect"),
  customThemePickers: document.getElementById("customThemePickers"),
  customBgInput: document.getElementById("customBgInput"),
  customAccentInput: document.getElementById("customAccentInput"),
  resetFlatBtn: document.getElementById("resetFlatBtn"),
  saveCustomBtn: document.getElementById("saveCustomBtn"),
  preampReadout: document.getElementById("preampReadout"),
  canvas: document.getElementById("eqCanvas"),
  selectedBandLabel: document.getElementById("selectedBandLabel"),
  qSlider: document.getElementById("qSlider"),
  fadersGrid: document.getElementById("fadersGrid"),
  bassSlider: document.getElementById("bassSlider"),
  bassVal: document.getElementById("bassVal"),
  spatialSlider: document.getElementById("spatialSlider"),
  spatialVal: document.getElementById("spatialVal"),
  autoPreampChk: document.getElementById("autoPreampChk"),
  limiterChk: document.getElementById("limiterChk"),
  edgeGlowChk: document.getElementById("edgeGlowChk"),
  autoEqInput: document.getElementById("autoEqInput"),
  exportJsonBtn: document.getElementById("exportJsonBtn"),
  importJsonInput: document.getElementById("importJsonInput")
};

function allPresets() {
  return [...BUILT_IN_PRESETS, ...(state.customPresets || [])];
}

async function loadState() {
  if (api && api.storage && api.storage.local) {
    const res = await api.storage.local.get("equiliser_config_v2_2");
    if (res && res.equiliser_config_v2_2) {
      state = sanitizeConfig(res.equiliser_config_v2_2);
      return;
    }
  }
  const raw = localStorage.getItem("equiliser_config_v2_2");
  if (raw) {
    try {
      state = sanitizeConfig(JSON.parse(raw));
    } catch {
      state = defaultConfig();
    }
  }
}

async function persistState() {
  state = sanitizeConfig(state);
  if (api && api.storage && api.storage.local) {
    await api.storage.local.set({ equiliser_config_v2_2: state });
    if (api.runtime && api.runtime.sendMessage) {
      api.runtime.sendMessage({ type: "EQUILISER_BADGE_SYNC", dspEnabled: state.dspEnabled }).catch(() => {});
    }
  } else {
    localStorage.setItem("equiliser_config_v2_2", JSON.stringify(state));
  }
  renderUI();
}

function rebuildPresetDropdown() {
  els.presetSelect.innerHTML = "";
  for (const p of allPresets()) {
    const opt = document.createElement("option");
    opt.value = p.id;
    opt.textContent = p.id === state.activePresetId && state.isModifiedFromPreset ? `${p.name} • Edited` : p.name;
    if (p.id === state.activePresetId) opt.selected = true;
    els.presetSelect.appendChild(opt);
  }
}

function rebuildThemeDropdown() {
  els.themeSelect.innerHTML = "";
  for (const t of BACKGROUND_THEMES) {
    const opt = document.createElement("option");
    opt.value = t.key;
    opt.textContent = t.title;
    if (t.key === state.backgroundTheme) opt.selected = true;
    els.themeSelect.appendChild(opt);
  }
}

function applyThemeTokens() {
  const pal = resolveThemePalette(state);
  const root = document.documentElement;
  root.style.setProperty("--bg-glass", pal.bgGlass);
  root.style.setProperty("--card-bg", pal.cardBg);
  root.style.setProperty("--card-border", pal.border);
  root.style.setProperty("--cyan", pal.accent);
  root.style.setProperty("--mint", pal.accent2);
  root.style.setProperty("--text-main", pal.textMain);
  root.style.setProperty("--text-dim", pal.textDim);
  root.style.colorScheme = pal.isLight ? "light" : "dark";
  document.body.style.background = `linear-gradient(180deg, ${pal.bgTop}, ${pal.bgBottom})`;
  els.customThemePickers.hidden = state.backgroundTheme !== "CUSTOM_GRADIENT";
  return pal;
}

function rebuildFaders() {
  els.fadersGrid.innerHTML = "";
  state.bands.forEach((band, idx) => {
    const col = document.createElement("div");
    col.className = `fader-col${idx === selectedBandIndex ? " selected" : ""}`;

    const val = document.createElement("span");
    val.className = "fader-val";
    val.textContent = `${band.gainDb >= 0 ? "+" : ""}${band.gainDb.toFixed(1)}`;

    const wrap = document.createElement("div");
    wrap.className = "v-slider-wrap";

    const input = document.createElement("input");
    input.type = "range";
    input.className = "v-slider";
    input.min = "-12";
    input.max = "12";
    input.step = "0.1";
    input.value = String(band.gainDb);

    input.addEventListener("input", (e) => {
      selectedBandIndex = idx;
      state.bands[idx].gainDb = parseFloat(e.target.value);
      state.isModifiedFromPreset = true;
      persistState();
    });

    col.addEventListener("click", () => {
      selectedBandIndex = idx;
      renderUI();
    });

    const freq = document.createElement("span");
    freq.className = "fader-freq";
    freq.textContent = ISO_SHORT_LABELS[idx];

    wrap.appendChild(input);
    col.appendChild(val);
    col.appendChild(wrap);
    col.appendChild(freq);
    els.fadersGrid.appendChild(col);
  });
}

function drawGraph() {
  const pal = resolveThemePalette(state);
  const ctx = els.canvas.getContext("2d");
  const w = els.canvas.width;
  const h = els.canvas.height;
  ctx.clearRect(0, 0, w, h);

  // Live Safari tab spectrum bars backdrop
  const barW = w / 32;
  for (let i = 0; i < 32; i++) {
    const bh = liveBins[i] * (h - 14);
    if (bh > 1) {
      ctx.fillStyle = pal.accent2 + "44";
      ctx.fillRect(i * barW + 1, h - bh, Math.max(2, barW - 2), bh);
    }
  }

  // dB grid lines
  const midY = h * 0.5;
  ctx.strokeStyle = "rgba(255,255,255,0.12)";
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(0, midY);
  ctx.lineTo(w, midY);
  ctx.stroke();

  const curve = compositeResponseCurve(state.bands, state.bassBoostPercent, 140);
  ctx.beginPath();
  curve.forEach((pt, idx) => {
    const x = (idx / (curve.length - 1)) * w;
    const g = state.dspEnabled ? Math.max(-15, Math.min(15, pt.gainDb)) : 0;
    const y = midY - (g / 15) * (h * 0.43);
    if (idx === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  });

  const grad = ctx.createLinearGradient(0, 0, w, 0);
  grad.addColorStop(0, pal.accent);
  grad.addColorStop(1, pal.accent2);
  ctx.strokeStyle = grad;
  ctx.lineWidth = 2.4;
  ctx.stroke();
}

function renderUI() {
  applyThemeTokens();
  els.powerBtn.classList.toggle("active", state.dspEnabled);
  els.statusPill.classList.toggle("active", state.dspEnabled);
  els.statusPill.textContent = state.dspEnabled ? "SAFARI vDSP ON" : "BYPASSED";

  const activePreset = allPresets().find((p) => p.id === state.activePresetId);
  els.subtitle.textContent = activePreset ? activePreset.subtitle : "Custom Apple Silicon Curve";

  const effPre = effectivePreampDb(state.preampDb, state.autoPreamp, state.bands, state.bassBoostPercent);
  els.preampReadout.textContent = `Preamp ${effPre >= 0 ? "+" : ""}${effPre.toFixed(1)} dB • ${state.limiterEnabled ? "-0.1 dBFS SAFE" : "UNLIMITED"}`;

  const selBand = state.bands[selectedBandIndex] || state.bands[0];
  els.selectedBandLabel.textContent = `${ISO_FULL_LABELS[selectedBandIndex]} Q: ${selBand.qFactor.toFixed(2)}`;
  els.qSlider.value = String(selBand.qFactor);

  els.bassSlider.value = String(state.bassBoostPercent);
  els.bassVal.textContent = `${Math.round(state.bassBoostPercent)}%`;
  els.spatialSlider.value = String(state.virtualizerPercent);
  els.spatialVal.textContent = `${Math.round(state.virtualizerPercent)}%`;

  els.autoPreampChk.checked = Boolean(state.autoPreamp);
  els.limiterChk.checked = Boolean(state.limiterEnabled);
  els.edgeGlowChk.checked = Boolean(state.edgeLightingEnabled);

  rebuildPresetDropdown();
  rebuildThemeDropdown();
  rebuildFaders();
  drawGraph();
}

function hexToArgbNum(hex) {
  const clean = String(hex || "#00e5ff").replace("#", "");
  return (0xff000000 | parseInt(clean, 16)) >>> 0;
}

els.themeSelect.addEventListener("change", (e) => {
  state.backgroundTheme = e.target.value;
  persistState();
});

els.customBgInput.addEventListener("input", (e) => {
  state.backgroundTheme = "CUSTOM_GRADIENT";
  state.customBackgroundPrimaryArgb = hexToArgbNum(e.target.value);
  persistState();
});

els.customAccentInput.addEventListener("input", (e) => {
  state.backgroundTheme = "CUSTOM_GRADIENT";
  state.customThemeAccentArgb = hexToArgbNum(e.target.value);
  persistState();
});

// Wire Events
els.powerBtn.addEventListener("click", () => {
  state.dspEnabled = !state.dspEnabled;
  persistState();
});

els.presetSelect.addEventListener("change", (e) => {
  const chosen = allPresets().find((p) => p.id === e.target.value);
  if (!chosen) return;
  state.activePresetId = chosen.id;
  state.isModifiedFromPreset = false;
  state.bands = chosen.bands.map((b) => ({ ...b }));
  state.preampDb = chosen.preampDb;
  state.autoPreamp = chosen.autoPreamp;
  state.bassBoostPercent = chosen.bassBoostPercent;
  state.virtualizerPercent = chosen.virtualizerPercent;
  state.limiterEnabled = chosen.limiterEnabled;
  persistState();
});

els.resetFlatBtn.addEventListener("click", () => {
  state.bands.forEach((b) => { b.gainDb = 0; b.qFactor = 1.41; });
  state.isModifiedFromPreset = true;
  persistState();
});

els.saveCustomBtn.addEventListener("click", () => {
  const name = prompt("Custom Preset Name:", "My M4 Safari Curve");
  if (!name) return;
  const id = `custom_${Math.random().toString(16).slice(2, 10)}`;
  state.customPresets.push({
    id,
    name: name.trim(),
    subtitle: "Custom Safari Apple Silicon 10-band curve",
    category: "Custom",
    isBuiltIn: false,
    bands: state.bands.map((b) => ({ ...b })),
    preampDb: state.preampDb,
    autoPreamp: state.autoPreamp,
    bassBoostPercent: state.bassBoostPercent,
    virtualizerPercent: state.virtualizerPercent,
    limiterEnabled: state.limiterEnabled,
    stageMode: state.stageMode
  });
  state.activePresetId = id;
  state.isModifiedFromPreset = false;
  persistState();
});

els.qSlider.addEventListener("input", (e) => {
  state.bands[selectedBandIndex].qFactor = parseFloat(e.target.value);
  state.isModifiedFromPreset = true;
  persistState();
});

els.bassSlider.addEventListener("input", (e) => {
  state.bassBoostPercent = parseFloat(e.target.value);
  state.isModifiedFromPreset = true;
  persistState();
});

els.spatialSlider.addEventListener("input", (e) => {
  state.virtualizerPercent = parseFloat(e.target.value);
  state.isModifiedFromPreset = true;
  persistState();
});

els.autoPreampChk.addEventListener("change", (e) => {
  state.autoPreamp = e.target.checked;
  persistState();
});

els.limiterChk.addEventListener("change", (e) => {
  state.limiterEnabled = e.target.checked;
  persistState();
});

els.edgeGlowChk.addEventListener("change", (e) => {
  state.edgeLightingEnabled = e.target.checked;
  persistState();
});

els.autoEqInput.addEventListener("change", async (e) => {
  const file = e.target.files && e.target.files[0];
  if (!file) return;
  try {
    const text = await file.text();
    const preset = parseAutoEqText(text, file.name);
    state.customPresets.push(preset);
    state.activePresetId = preset.id;
    state.bands = preset.bands.map((b) => ({ ...b }));
    state.isModifiedFromPreset = false;
    await persistState();
  } catch (err) {
    alert(`AutoEQ import error: ${err.message}`);
  }
});

els.exportJsonBtn.addEventListener("click", () => {
  const payload = createBackupPayload(state);
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = "equiliser_m4_safari_backup.json";
  a.click();
  URL.revokeObjectURL(url);
});

els.importJsonInput.addEventListener("change", async (e) => {
  const file = e.target.files && e.target.files[0];
  if (!file) return;
  try {
    const raw = await file.text();
    state = mergeBackupPayload(state, raw);
    await persistState();
  } catch (err) {
    alert(`Backup import error: ${err.message}`);
  }
});

async function pollActiveTabSpectrum() {
  if (!api || !api.tabs || !api.tabs.query) return;
  try {
    const tabs = await api.tabs.query({ active: true, currentWindow: true });
    if (tabs && tabs[0] && tabs[0].id != null) {
      const resp = await api.tabs.sendMessage(tabs[0].id, { type: "EQUILISER_GET_TAB_SPECTRUM" });
      if (resp && resp.active && Array.isArray(resp.bins) && resp.bins.length === 32) {
        liveBins = resp.bins;
        drawGraph();
      }
    }
  } catch {
    // Active tab has no media element yet
  }
}

loadState().then(() => {
  renderUI();
  setInterval(pollActiveTabSpectrum, 65);
});
