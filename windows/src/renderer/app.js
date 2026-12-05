import {
  BUILT_IN_PRESETS,
  ISO_SHORT_LABELS,
  computeFrequencyResponseCurve,
  getAutoEqProfile,
  searchAutoEqProfiles
} from "../shared/dsp-core.mjs";
import { AudioPreviewController } from "./audio-preview.js";
import { VisualizerRenderer, resolvePaletteColors } from "./visualizer.js";

let state = null;
let config = null;
let animationsPaused = false;
let windowHidden = typeof document !== "undefined" ? Boolean(document.hidden) : false;
let lastPausedRendered = false;
let latestFrame = { isPlaying: false, bins: new Array(32).fill(0) };

const vizCanvas = document.getElementById("vizCanvas");
const curveCanvas = document.getElementById("curveCanvas");
const visualizer = new VisualizerRenderer(vizCanvas);

const preview = new AudioPreviewController((frame) => {
  latestFrame = frame;
  window.equiliserApi.reportPreviewAudio(frame);
  renderVisualizer();
});

function playPop() {
  preview.playPop(Boolean(config?.uiSoundsEnabled));
}

function activeThemeMeta() {
  return (state?.themes || []).find((t) => t.id === config?.backgroundTheme) || {
    accentPrimary: "#00E5FF",
    accentSecondary: "#00E676"
  };
}

function applyThemeToDom() {
  if (!config) return;
  document.body.setAttribute("data-theme", config.backgroundTheme || "AMOLED_PITCH_BLACK");
  const customPickers = document.getElementById("customThemePickers");
  if (config.backgroundTheme === "CUSTOM_GRADIENT") {
    customPickers.style.display = "flex";
    document.documentElement.style.setProperty(
      "--bg-root",
      `linear-gradient(145deg, ${config.customBgStart} 0%, ${config.customBgEnd} 100%)`
    );
    document.documentElement.style.setProperty("--accent-1", config.customAccent || "#7C4DFF");
  } else {
    customPickers.style.display = "none";
    document.documentElement.style.removeProperty("--bg-root");
    document.documentElement.style.removeProperty("--accent-1");
  }
}

function renderFrequencyCurve() {
  if (!config || windowHidden) return;
  const rect = curveCanvas.getBoundingClientRect();
  const w = rect.width || curveCanvas.clientWidth || 600;
  const h = rect.height || curveCanvas.clientHeight || 110;
  const dpr = window.devicePixelRatio || 1;
  curveCanvas.width = Math.floor(w * dpr);
  curveCanvas.height = Math.floor(h * dpr);
  const ctx = curveCanvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, w, h);

  ctx.strokeStyle = "rgba(255,255,255,0.12)";
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(0, h * 0.5);
  ctx.lineTo(w, h * 0.5);
  ctx.stroke();

  const pts = computeFrequencyResponseCurve(config, 48000, 96);
  const theme = activeThemeMeta();
  const grad = ctx.createLinearGradient(0, 0, w, 0);
  grad.addColorStop(0, theme.accentPrimary);
  grad.addColorStop(1, theme.accentSecondary);

  ctx.beginPath();
  pts.forEach((pt, idx) => {
    const x = (idx / (pts.length - 1)) * w;
    const g = config.dspEnabled ? Math.max(-14, Math.min(14, pt.gainDb)) : 0;
    const y = h * 0.5 - (g / 14) * (h * 0.42);
    if (idx === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  });
  ctx.strokeStyle = grad;
  ctx.lineWidth = 2.4;
  ctx.stroke();
}

function renderVisualizer() {
  if (!config || windowHidden) return;
  const theme = activeThemeMeta();
  const colors = resolvePaletteColors(
    config.visualizerPalette,
    config.backgroundTheme === "CUSTOM_GRADIENT" ? config.customAccent : theme.accentPrimary,
    theme.accentSecondary
  );
  const paused = animationsPaused || !config.visualizerEnabled || !latestFrame?.isPlaying;
  if (paused) {
    if (lastPausedRendered) return;
    lastPausedRendered = true;
  } else {
    lastPausedRendered = false;
  }
  visualizer.render(latestFrame, config.visualizerStyle, colors, animationsPaused || !config.visualizerEnabled);
}

function renderAutoEqSelect() {
  const sel = document.getElementById("autoEqProfileSelect");
  const query = document.getElementById("autoEqSearchInput").value || "";
  const matches = searchAutoEqProfiles(query);
  sel.innerHTML = "";

  const noneOpt = document.createElement("option");
  noneOpt.value = "";
  noneOpt.textContent = "None (Uncalibrated)";
  if (!config.autoEqProfileId) noneOpt.selected = true;
  sel.appendChild(noneOpt);

  for (const p of matches) {
    const opt = document.createElement("option");
    opt.value = p.id;
    opt.textContent = `${p.brand} ${p.model} (${p.category})`;
    if (p.id === config.autoEqProfileId) opt.selected = true;
    sel.appendChild(opt);
  }
  if (config.autoEqProfileId && !matches.some((m) => m.id === config.autoEqProfileId)) {
    const cur = getAutoEqProfile(config.autoEqProfileId);
    if (cur) {
      const opt = document.createElement("option");
      opt.value = cur.id;
      opt.textContent = `${cur.brand} ${cur.model} (${cur.category})`;
      opt.selected = true;
      sel.appendChild(opt);
    }
  }
}

async function refreshAppSessions() {
  const container = document.getElementById("appSessionsList");
  if (!container) return;
  const sessions = await window.equiliserApi.listAppSessions();
  container.innerHTML = "";
  if (!Array.isArray(sessions) || sessions.length === 0) {
    const empty = document.createElement("div");
    empty.className = "muted";
    empty.textContent = "Active WASAPI app audio sessions appear here automatically.";
    container.appendChild(empty);
    return;
  }

  for (const s of sessions) {
    const row = document.createElement("div");
    row.style.cssText = "display:flex; align-items:center; gap:8px; padding:4px 6px; border-radius:8px; background:var(--bg-elevated);";

    const name = document.createElement("span");
    name.style.cssText = "width:105px; font-size:12px; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;";
    name.textContent = s.name || `PID ${s.pid}`;

    const muteBtn = document.createElement("button");
    muteBtn.className = "btn";
    muteBtn.style.cssText = "padding:2px 7px; font-size:11px;";
    let isMuted = Boolean(s.muted);
    let volVal = Math.round((Number(s.volume ?? 1) || 0) * 100);
    muteBtn.textContent = isMuted ? "Muted" : "Mute";

    const volSlider = document.createElement("input");
    volSlider.type = "range";
    volSlider.min = "0";
    volSlider.max = "100";
    volSlider.step = "1";
    volSlider.value = String(volVal);
    volSlider.style.flex = "1";

    const pct = document.createElement("span");
    pct.className = "muted";
    pct.style.cssText = "width:38px; text-align:right; font-size:11px;";
    pct.textContent = `${volVal}%`;

    muteBtn.addEventListener("click", async () => {
      isMuted = !isMuted;
      muteBtn.textContent = isMuted ? "Muted" : "Mute";
      await window.equiliserApi.setAppSessionVolume(s.pid, volVal / 100, isMuted);
    });

    volSlider.addEventListener("input", async (e) => {
      volVal = Number(e.target.value);
      pct.textContent = `${volVal}%`;
      await window.equiliserApi.setAppSessionVolume(s.pid, volVal / 100, isMuted);
    });

    row.append(name, muteBtn, volSlider, pct);
    container.appendChild(row);
  }
}

function renderEqGrid() {
  const grid = document.getElementById("eqGrid");
  grid.innerHTML = "";
  (config.bands || []).forEach((band, idx) => {
    const col = document.createElement("div");
    col.className = "band-col";

    const val = document.createElement("span");
    val.className = "band-val";
    val.textContent = `${band.gainDb >= 0 ? "+" : ""}${band.gainDb.toFixed(1)}`;

    const slider = document.createElement("input");
    slider.type = "range";
    slider.className = "band-slider";
    slider.min = "-12";
    slider.max = "12";
    slider.step = "0.5";
    slider.value = String(band.gainDb);
    slider.addEventListener("input", async (e) => {
      const nextGain = Number(e.target.value);
      val.textContent = `${nextGain >= 0 ? "+" : ""}${nextGain.toFixed(1)}`;
      const nextBands = config.bands.map((b, i) => (i === idx ? { ...b, gainDb: nextGain } : b));
      config = await window.equiliserApi.updateConfig({ bands: nextBands, autoGenrePresetMode: false });
      syncUi();
    });

    const qInput = document.createElement("input");
    qInput.type = "number";
    qInput.className = "q-input";
    qInput.min = "0.5";
    qInput.max = "4.0";
    qInput.step = "0.05";
    qInput.value = Number(band.qFactor).toFixed(2);
    qInput.title = "Q-Factor";
    qInput.addEventListener("change", async (e) => {
      const nextQ = Number(e.target.value);
      const nextBands = config.bands.map((b, i) => (i === idx ? { ...b, qFactor: nextQ } : b));
      config = await window.equiliserApi.updateConfig({ bands: nextBands, autoGenrePresetMode: false });
      syncUi();
    });

    const freq = document.createElement("span");
    freq.className = "band-freq";
    freq.textContent = ISO_SHORT_LABELS[idx];

    col.append(val, slider, qInput, freq);
    grid.appendChild(col);
  });
}

function renderPresets() {
  const list = document.getElementById("presetList");
  list.innerHTML = "";
  const all = [...BUILT_IN_PRESETS, ...(config.customPresets || [])];
  for (const preset of all) {
    const btn = document.createElement("button");
    btn.className = `preset-item${preset.id === config.activePresetId ? " active" : ""}`;
    const pName = document.createElement("div");
    pName.className = "p-name";
    pName.textContent = preset.name;
    const pCat = document.createElement("div");
    pCat.className = "p-cat";
    pCat.textContent = preset.category || "Custom";
    btn.append(pName, pCat);
    btn.addEventListener("click", async () => {
      playPop();
      config = await window.equiliserApi.selectPreset(preset.id);
      syncUi();
    });
    list.appendChild(btn);
  }
}

function populateSelect(id, items, labelKey = "title") {
  const el = document.getElementById(id);
  el.innerHTML = "";
  for (const item of items) {
    const opt = document.createElement("option");
    opt.value = item.id;
    opt.textContent = item[labelKey] || item.shortLabel || item.name || item.id;
    el.appendChild(opt);
  }
}

function syncUi() {
  if (!config) return;
  applyThemeToDom();
  preview.applyConfig(config);

  const masterBtn = document.getElementById("masterToggleBtn");
  masterBtn.textContent = config.dspEnabled ? "DSP: ON" : "DSP: BYPASSED";
  masterBtn.classList.toggle("primary", config.dspEnabled);

  document.getElementById("stageModeSelect").value = config.stageMode;
  document.getElementById("preampSlider").value = String(config.preampDb);
  document.getElementById("preampVal").textContent = `${config.preampDb.toFixed(1)} dB`;
  document.getElementById("autoPreampToggle").checked = Boolean(config.autoPreamp);
  document.getElementById("bassBoostSlider").value = String(config.bassBoostPercent);
  document.getElementById("bassBoostVal").textContent = `${Math.round(config.bassBoostPercent)}%`;
  document.getElementById("subPunchSlider").value = String(config.subBassPunchPercent || 0);
  document.getElementById("subPunchVal").textContent = `${Math.round(config.subBassPunchPercent || 0)}%`;
  document.getElementById("fidelitySlider").value = String(config.fidelityEnhancerPercent || 0);
  document.getElementById("fidelityVal").textContent = `${Math.round(config.fidelityEnhancerPercent || 0)}%`;
  document.getElementById("virtualizerSlider").value = String(config.virtualizerPercent);
  document.getElementById("virtualizerVal").textContent = `${Math.round(config.virtualizerPercent)}%`;

  document.getElementById("binaural3dToggle").checked = Boolean(config.binaural3dEnabled);
  document.getElementById("binauralControlsWrap").style.display = config.binaural3dEnabled ? "flex" : "none";
  document.getElementById("binauralIntSlider").value = String(config.binauralSurroundIntensityPercent ?? 60);
  document.getElementById("binauralIntVal").textContent = `${Math.round(config.binauralSurroundIntensityPercent ?? 60)}%`;
  document.getElementById("binauralRoomSlider").value = String(config.binauralRoomSizePercent ?? 40);
  document.getElementById("binauralRoomVal").textContent = `${Math.round(config.binauralRoomSizePercent ?? 40)}%`;

  document.getElementById("orbit3dToggle").checked = Boolean(config.orbit3dEnabled);
  document.getElementById("orbitControlsWrap").style.display = config.orbit3dEnabled ? "flex" : "none";
  document.getElementById("orbitSpeedSlider").value = String(config.orbit3dSpeedHz ?? 0.14);
  document.getElementById("orbitSpeedVal").textContent = `${Number(config.orbit3dSpeedHz ?? 0.14).toFixed(2)} Hz`;
  document.getElementById("orbitDepthSlider").value = String(config.orbit3dDepthPercent ?? 80);
  document.getElementById("orbitDepthVal").textContent = `${Math.round(config.orbit3dDepthPercent ?? 80)}%`;

  const bal = Number(config.stereoBalance || 0);
  document.getElementById("balanceSlider").value = String(bal);
  document.getElementById("balanceVal").textContent = Math.abs(bal) < 2 ? "Center" : (bal < 0 ? `L ${Math.round(-bal)}%` : `R ${Math.round(bal)}%`);

  document.getElementById("nightModeToggle").checked = Boolean(config.nightModeEnabled);
  document.getElementById("limiterToggle").checked = Boolean(config.limiterEnabled);

  document.getElementById("themeSelect").value = config.backgroundTheme;
  document.getElementById("customBgStart").value = config.customBgStart;
  document.getElementById("customBgEnd").value = config.customBgEnd;
  document.getElementById("customAccent").value = config.customAccent;

  document.getElementById("vizStyleSelect").value = config.visualizerStyle;
  document.getElementById("vizPaletteSelect").value = config.visualizerPalette;
  document.getElementById("vizEnabledToggle").checked = Boolean(config.visualizerEnabled);

  document.getElementById("edgeEnabledToggle").checked = Boolean(config.edgeGlow?.enabled);
  document.getElementById("edgeMultiMonToggle").checked = Boolean(config.edgeGlow?.multiMonitor);
  document.getElementById("edgeTriggerSelect").value = config.edgeGlow?.triggerMode || "FULL_SPECTRUM";
  document.getElementById("edgeColorSelect").value = config.edgeGlow?.colorTheme || "ADAPTIVE_THEME";
  document.getElementById("edgeThickSlider").value = String(config.edgeGlow?.thicknessDp || 4);
  document.getElementById("edgeThickVal").textContent = `${config.edgeGlow?.thicknessDp || 4} px`;
  document.getElementById("edgeSensSlider").value = String(config.edgeGlow?.beatSensitivity || 1.25);
  document.getElementById("edgeSensVal").textContent = `${Number(config.edgeGlow?.beatSensitivity || 1.25).toFixed(2)}x`;

  document.getElementById("startupToggle").checked = Boolean(config.launchAtStartup);
  document.getElementById("trayToggle").checked = Boolean(config.minimizeToTray);
  document.getElementById("idlePauseToggle").checked = Boolean(config.pauseWhenIdle);
  document.getElementById("hotkeysToggle").checked = Boolean(config.globalHotkeys?.enabled);
  document.getElementById("apoToggle").checked = Boolean(config.apoIntegration);
  document.getElementById("popSoundToggle").checked = Boolean(config.uiSoundsEnabled);
  document.getElementById("autoGenreToggle").checked = Boolean(config.autoGenrePresetMode);

  const autoStatusEl = document.getElementById("autoGenreStatus");
  if (config.autoGenrePresetMode) {
    const activeP = [...BUILT_IN_PRESETS, ...(config.customPresets || [])].find((p) => p.id === config.activePresetId);
    autoStatusEl.style.display = "block";
    autoStatusEl.textContent = `Active (Auto): ${activeP ? activeP.name : config.activePresetId}`;
  } else {
    autoStatusEl.style.display = "none";
  }

  renderAutoEqSelect();
  renderPresets();
  renderEqGrid();
  lastPausedRendered = false;
  renderFrequencyCurve();
  renderVisualizer();
}

function downloadText(filename, text) {
  const blob = new Blob([text], { type: "text/plain;charset=utf-8" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  a.click();
  URL.revokeObjectURL(a.href);
}

async function init() {
  state = await window.equiliserApi.getInitialState();
  config = state.config;

  populateSelect("themeSelect", state.themes, "title");
  populateSelect("vizStyleSelect", state.visualizerStyles, "title");
  populateSelect("vizPaletteSelect", state.visualizerPalettes, "title");
  populateSelect("edgeTriggerSelect", state.edgeTriggerModes, "shortLabel");
  populateSelect("edgeColorSelect", state.edgeColorThemes, "title");
  populateSelect("deviceSelect", state.devices, "name");
  if (config.selectedDeviceId) {
    document.getElementById("deviceSelect").value = config.selectedDeviceId;
  }

  document.getElementById("wasapiBadge").textContent = state.nativeWasapi ? "WASAPI 64-BIT LIVE" : "DSP PREVIEW MODE";

  document.getElementById("minBtn").addEventListener("click", () => window.equiliserApi.setWindowAction("minimize"));
  document.getElementById("maxBtn").addEventListener("click", () => window.equiliserApi.setWindowAction("maximize"));
  document.getElementById("closeBtn").addEventListener("click", () => window.equiliserApi.setWindowAction("close"));

  document.getElementById("masterToggleBtn").addEventListener("click", async () => {
    playPop();
    config = await window.equiliserApi.updateConfig({ dspEnabled: !config.dspEnabled });
    syncUi();
  });

  document.getElementById("previewBtn").addEventListener("click", () => {
    playPop();
    preview.togglePreview(config, (active) => {
      document.getElementById("previewBtn").textContent = active ? "■ Stop Preview" : "▶ Preview 2.5s";
    });
  });

  document.getElementById("flatResetBtn").addEventListener("click", async () => {
    playPop();
    const flatBands = config.bands.map((b) => ({ ...b, gainDb: 0, qFactor: 1.41, enabled: true }));
    config = await window.equiliserApi.updateConfig({ bands: flatBands, bassBoostPercent: 0, virtualizerPercent: 0, autoGenrePresetMode: false });
    syncUi();
  });

  document.getElementById("autoEqSearchInput").addEventListener("input", () => renderAutoEqSelect());
  document.getElementById("autoEqProfileSelect").addEventListener("change", async (e) => {
    playPop();
    config = await window.equiliserApi.updateConfig({ autoEqProfileId: e.target.value || null });
    syncUi();
  });
  document.getElementById("clearAutoEqBtn").addEventListener("click", async () => {
    playPop();
    document.getElementById("autoEqSearchInput").value = "";
    config = await window.equiliserApi.updateConfig({ autoEqProfileId: null });
    syncUi();
  });
  document.getElementById("refreshAppsBtn").addEventListener("click", () => refreshAppSessions());

  const bindUpdate = (id, event, mapper) => {
    document.getElementById(id).addEventListener(event, async (e) => {
      config = await window.equiliserApi.updateConfig(mapper(e));
      syncUi();
    });
  };

  bindUpdate("deviceSelect", "change", (e) => ({ selectedDeviceId: e.target.value }));
  bindUpdate("stageModeSelect", "change", (e) => ({ stageMode: e.target.value }));
  bindUpdate("preampSlider", "input", (e) => ({ preampDb: Number(e.target.value) }));
  bindUpdate("autoPreampToggle", "change", (e) => ({ autoPreamp: e.target.checked }));
  bindUpdate("bassBoostSlider", "input", (e) => ({ bassBoostPercent: Number(e.target.value) }));
  bindUpdate("subPunchSlider", "input", (e) => ({ subBassPunchPercent: Number(e.target.value) }));
  bindUpdate("fidelitySlider", "input", (e) => ({ fidelityEnhancerPercent: Number(e.target.value) }));
  bindUpdate("virtualizerSlider", "input", (e) => ({ virtualizerPercent: Number(e.target.value) }));
  bindUpdate("binaural3dToggle", "change", (e) => ({ binaural3dEnabled: e.target.checked }));
  bindUpdate("binauralIntSlider", "input", (e) => ({ binauralSurroundIntensityPercent: Number(e.target.value) }));
  bindUpdate("binauralRoomSlider", "input", (e) => ({ binauralRoomSizePercent: Number(e.target.value) }));
  bindUpdate("orbit3dToggle", "change", (e) => ({ orbit3dEnabled: e.target.checked }));
  bindUpdate("orbitSpeedSlider", "input", (e) => ({ orbit3dSpeedHz: Number(e.target.value) }));
  bindUpdate("orbitDepthSlider", "input", (e) => ({ orbit3dDepthPercent: Number(e.target.value) }));
  bindUpdate("balanceSlider", "input", (e) => ({ stereoBalance: Number(e.target.value) }));
  bindUpdate("nightModeToggle", "change", (e) => ({ nightModeEnabled: e.target.checked }));
  bindUpdate("limiterToggle", "change", (e) => ({ limiterEnabled: e.target.checked }));

  bindUpdate("themeSelect", "change", (e) => ({ backgroundTheme: e.target.value }));
  bindUpdate("customBgStart", "input", (e) => ({ customBgStart: e.target.value }));
  bindUpdate("customBgEnd", "input", (e) => ({ customBgEnd: e.target.value }));
  bindUpdate("customAccent", "input", (e) => ({ customAccent: e.target.value }));

  bindUpdate("vizStyleSelect", "change", (e) => ({ visualizerStyle: e.target.value }));
  bindUpdate("vizPaletteSelect", "change", (e) => ({ visualizerPalette: e.target.value }));
  bindUpdate("vizEnabledToggle", "change", (e) => ({ visualizerEnabled: e.target.checked }));

  bindUpdate("edgeEnabledToggle", "change", (e) => ({ edgeGlow: { ...config.edgeGlow, enabled: e.target.checked } }));
  bindUpdate("edgeMultiMonToggle", "change", (e) => ({ edgeGlow: { ...config.edgeGlow, multiMonitor: e.target.checked } }));
  bindUpdate("edgeTriggerSelect", "change", (e) => ({ edgeGlow: { ...config.edgeGlow, triggerMode: e.target.value } }));
  bindUpdate("edgeColorSelect", "change", (e) => ({ edgeGlow: { ...config.edgeGlow, colorTheme: e.target.value } }));
  bindUpdate("edgeThickSlider", "input", (e) => ({ edgeGlow: { ...config.edgeGlow, thicknessDp: Number(e.target.value) } }));
  bindUpdate("edgeSensSlider", "input", (e) => ({ edgeGlow: { ...config.edgeGlow, beatSensitivity: Number(e.target.value) } }));

  bindUpdate("startupToggle", "change", (e) => ({ launchAtStartup: e.target.checked }));
  bindUpdate("trayToggle", "change", (e) => ({ minimizeToTray: e.target.checked }));
  bindUpdate("idlePauseToggle", "change", (e) => ({ pauseWhenIdle: e.target.checked }));
  bindUpdate("hotkeysToggle", "change", (e) => ({ globalHotkeys: { ...config.globalHotkeys, enabled: e.target.checked } }));
  bindUpdate("apoToggle", "change", (e) => ({ apoIntegration: e.target.checked }));
  bindUpdate("popSoundToggle", "change", (e) => ({ uiSoundsEnabled: e.target.checked }));
  bindUpdate("autoGenreToggle", "change", (e) => ({ autoGenrePresetMode: e.target.checked }));

  document.getElementById("importAutoEqBtn").addEventListener("click", () => {
    playPop();
    document.getElementById("autoEqFileInput").click();
  });
  document.getElementById("autoEqFileInput").addEventListener("change", async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const text = await file.text();
    const res = await window.equiliserApi.importAutoEq(text, file.name);
    config = res.config;
    syncUi();
  });

  document.getElementById("exportGraphicBtn").addEventListener("click", async () => {
    playPop();
    const txt = await window.equiliserApi.exportGraphicEq();
    downloadText("equiliser-autoeq.txt", txt);
  });

  document.getElementById("exportBackupBtn").addEventListener("click", async () => {
    playPop();
    const json = await window.equiliserApi.exportBackupJson();
    downloadText("equiliser-backup.json", json);
  });

  document.getElementById("importBackupBtn").addEventListener("click", () => {
    playPop();
    document.getElementById("backupFileInput").click();
  });
  document.getElementById("backupFileInput").addEventListener("change", async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const raw = await file.text();
    config = await window.equiliserApi.importBackupJson(raw);
    syncUi();
  });

  window.equiliserApi.onConfigChanged((next) => {
    config = next;
    syncUi();
  });

  window.equiliserApi.onSpectrumFrame((frame) => {
    latestFrame = frame || latestFrame;
    const apoEl = document.getElementById("apoStatusText");
    apoEl.textContent = frame?.apoActive
      ? "WASAPI 64-Bit + Equalizer APO Synced"
      : "WASAPI 64-Bit Direct Engine Active";
    document.getElementById("statusText").textContent = frame?.isPlaying
      ? `${Math.round((frame.sampleRate || 48000) / 1000)} kHz • Live`
      : "Idle (Low CPU)";
    renderVisualizer();
  });

  window.equiliserApi.onPowerState((power) => {
    animationsPaused = Boolean(power?.animationsPaused);
    lastPausedRendered = false;
    renderVisualizer();
  });

  document.addEventListener("visibilitychange", () => {
    windowHidden = Boolean(document.hidden);
    if (!windowHidden) {
      lastPausedRendered = false;
      visualizer.resize();
      renderFrequencyCurve();
      renderVisualizer();
    }
  });

  const guideModal = document.getElementById("quickGuideModal");
  const guideTabs = Array.from(document.querySelectorAll(".guide-tab-btn"));
  const setGuideTab = (tab) => {
    guideTabs.forEach((btn) => btn.classList.toggle("active", btn.dataset.guideTab === tab));
    document.getElementById("guideTabTour").style.display = tab === "tour" ? "flex" : "none";
    document.getElementById("guideTabPrivacy").style.display = tab === "privacy" ? "flex" : "none";
  };
  const openQuickGuide = () => {
    setGuideTab("tour");
    guideModal.style.display = "flex";
  };
  const closeQuickGuide = async () => {
    guideModal.style.display = "none";
    if (config && !config.hasCompletedOnboarding) {
      config = await window.equiliserApi.updateConfig({ hasCompletedOnboarding: true });
      syncUi();
    }
  };

  document.getElementById("quickGuideBtn").addEventListener("click", () => {
    playPop();
    openQuickGuide();
  });
  document.getElementById("quickGuideCloseBtn").addEventListener("click", () => {
    playPop();
    closeQuickGuide();
  });
  document.getElementById("quickGuideDoneBtn").addEventListener("click", () => {
    playPop();
    closeQuickGuide();
  });
  guideModal.addEventListener("click", (e) => {
    if (e.target === guideModal) closeQuickGuide();
  });
  guideTabs.forEach((btn) => {
    btn.addEventListener("click", () => {
      playPop();
      setGuideTab(btn.dataset.guideTab);
    });
  });

  window.addEventListener("resize", () => {
    lastPausedRendered = false;
    visualizer.resize();
    renderFrequencyCurve();
    renderVisualizer();
  });

  visualizer.resize();
  syncUi();
  refreshAppSessions();

  if (!config.hasCompletedOnboarding) {
    openQuickGuide();
  }
}

init();
