import { app, BrowserWindow, globalShortcut, ipcMain, Menu, nativeImage, powerMonitor, screen, Tray } from "electron";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  APP_BACKGROUND_THEMES,
  AUTOEQ_HEADPHONE_PROFILES,
  BUILT_IN_PRESETS,
  EDGE_COLOR_THEMES,
  EDGE_TRIGGER_MODES,
  SmartAutoPresetTracker,
  VISUALIZER_PALETTES,
  VISUALIZER_STYLES,
  createBackupPayload,
  createDefaultWindowsConfig,
  exportGraphicEqText,
  getAutoEqProfile,
  mergeBackupPayload,
  parseAutoEqProfile,
  resolvePresetId,
  sanitizeWindowsConfig
} from "../shared/dsp-core.mjs";
import { WasapiBridge } from "./wasapi-bridge.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ASSETS_DIR = path.resolve(__dirname, "../../assets");
const RENDERER_DIR = path.resolve(__dirname, "../renderer");

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
}

let mainWindow = null;
let splashWindow = null;
let tray = null;
let edgeOverlays = new Map(); // displayId -> BrowserWindow
let spectrumTimer = null;
let isQuitting = false;
let previewFrame = null;
let previewExpiresAt = 0;

const wasapi = new WasapiBridge();
const autoPresetTracker = new SmartAutoPresetTracker();
let config = createDefaultWindowsConfig();

function configFilePath() {
  return path.join(app.getPath("userData"), "equiliser-config.json");
}

function loadConfigFromDisk() {
  try {
    const p = configFilePath();
    if (fs.existsSync(p)) {
      const parsed = JSON.parse(fs.readFileSync(p, "utf8"));
      config = sanitizeWindowsConfig(parsed);
    }
  } catch {
    config = createDefaultWindowsConfig();
  }
}

function saveConfigToDisk() {
  try {
    fs.mkdirSync(app.getPath("userData"), { recursive: true });
    fs.writeFileSync(configFilePath(), JSON.stringify(config, null, 2), "utf8");
  } catch {
    // ignore disk write errors
  }
}

function applyStartupSetting(enabled) {
  if (process.platform === "win32" || process.platform === "darwin") {
    try {
      app.setLoginItemSettings({
        openAtLogin: Boolean(enabled),
        args: ["--minimized"]
      });
    } catch {
      // ignore if unsupported in dev environment
    }
  }
}

function allPresets() {
  return [...BUILT_IN_PRESETS, ...(config.customPresets || [])];
}

function applyPresetToConfig(presetId, { keepAutoMode = false } = {}) {
  const resolved = resolvePresetId(presetId);
  const preset = allPresets().find((p) => p.id === resolved) || BUILT_IN_PRESETS[0];
  if (!preset) return;
  config = sanitizeWindowsConfig({
    ...config,
    activePresetId: preset.id,
    autoGenrePresetMode: keepAutoMode ? config.autoGenrePresetMode : false,
    bands: preset.bands,
    preampDb: preset.preampDb ?? 0,
    autoPreamp: preset.autoPreamp ?? true,
    bassBoostPercent: preset.bassBoostPercent ?? 0,
    virtualizerPercent: preset.virtualizerPercent ?? 0,
    limiterEnabled: preset.limiterEnabled ?? true,
    stageMode: preset.stageMode ?? "DUAL_PRE_POST"
  });
}

function broadcastConfig() {
  saveConfigToDisk();
  wasapi.updateDspConfig(config);
  applyStartupSetting(config.launchAtStartup);
  rebuildTrayMenu();
  syncEdgeOverlays();
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send("equiliser:config-changed", config);
  }
  for (const win of edgeOverlays.values()) {
    if (!win.isDestroyed()) {
      win.webContents.send("equiliser:config-changed", config);
    }
  }
}

function getTrayIcon() {
  const icoPath = path.join(ASSETS_DIR, "icon.ico");
  const pngPath = path.join(ASSETS_DIR, "icon.png");
  const target = fs.existsSync(icoPath) ? icoPath : pngPath;
  const img = nativeImage.createFromPath(target);
  return img.resize({ width: 16, height: 16 });
}

function rebuildTrayMenu() {
  if (!tray) return;
  const presets = allPresets();
  const presetItems = presets.map((p) => ({
    label: p.name,
    type: "radio",
    checked: p.id === config.activePresetId,
    click: () => {
      applyPresetToConfig(p.id);
      broadcastConfig();
    }
  }));

  const contextMenu = Menu.buildFromTemplate([
    {
      label: `Equiliser Pro (${config.dspEnabled ? "Active" : "Bypassed"})`,
      enabled: false
    },
    { type: "separator" },
    {
      label: "Toggle Equalizer",
      type: "checkbox",
      checked: config.dspEnabled,
      click: (item) => {
        config = sanitizeWindowsConfig({ ...config, dspEnabled: item.checked });
        broadcastConfig();
      }
    },
    {
      label: "✨ Auto Preset Mode (By Song)",
      type: "checkbox",
      checked: Boolean(config.autoGenrePresetMode),
      click: (item) => {
        autoPresetTracker.reset();
        config = sanitizeWindowsConfig({ ...config, autoGenrePresetMode: item.checked });
        broadcastConfig();
      }
    },
    {
      label: "Switch Presets",
      submenu: presetItems
    },
    { type: "separator" },
    {
      label: "Open Full UI",
      click: () => showMainWindow()
    },
    {
      label: "Launch at Windows Startup",
      type: "checkbox",
      checked: config.launchAtStartup,
      click: (item) => {
        config = sanitizeWindowsConfig({ ...config, launchAtStartup: item.checked });
        broadcastConfig();
      }
    },
    { type: "separator" },
    {
      label: "Quit",
      click: () => {
        isQuitting = true;
        app.quit();
      }
    }
  ]);

  tray.setToolTip(`Equiliser Pro — ${config.dspEnabled ? "DSP Active" : "Bypassed"}`);
  tray.setContextMenu(contextMenu);
}

function createTray() {
  tray = new Tray(getTrayIcon());
  tray.on("click", () => showMainWindow());
  tray.on("double-click", () => showMainWindow());
  rebuildTrayMenu();
}

function showMainWindow() {
  if (!mainWindow || mainWindow.isDestroyed()) {
    createMainWindow();
    return;
  }
  if (mainWindow.isMinimized()) mainWindow.restore();
  mainWindow.show();
  mainWindow.focus();
  notifyPowerState();
}

function notifyPowerState() {
  const visible = Boolean(mainWindow && !mainWindow.isDestroyed() && mainWindow.isVisible() && !mainWindow.isMinimized());
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send("equiliser:power-state", {
      windowVisible: visible,
      animationsPaused: config.pauseWhenIdle && !visible
    });
  }
}

function createSplashWindow() {
  splashWindow = new BrowserWindow({
    width: 360,
    height: 360,
    frame: false,
    transparent: false,
    backgroundColor: "#000000",
    resizable: false,
    center: true,
    alwaysOnTop: true,
    skipTaskbar: true,
    icon: path.join(ASSETS_DIR, "icon.ico"),
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false
    }
  });
  splashWindow.loadFile(path.join(RENDERER_DIR, "splash.html"));
}

function createMainWindow() {
  mainWindow = new BrowserWindow({
    width: 1180,
    height: 780,
    minWidth: 980,
    minHeight: 680,
    show: false,
    frame: false,
    titleBarStyle: "hidden",
    backgroundColor: "#000000",
    icon: path.join(ASSETS_DIR, "icon.ico"),
    webPreferences: {
      preload: path.join(__dirname, "preload.cjs"),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  mainWindow.loadFile(path.join(RENDERER_DIR, "index.html"));

  mainWindow.once("ready-to-show", () => {
    const startMinimized = process.argv.includes("--minimized");
    if (splashWindow && !splashWindow.isDestroyed()) {
      splashWindow.close();
      splashWindow = null;
    }
    if (!startMinimized) {
      mainWindow.show();
    }
    notifyPowerState();
  });

  mainWindow.on("minimize", () => notifyPowerState());
  mainWindow.on("restore", () => notifyPowerState());
  mainWindow.on("show", () => notifyPowerState());
  mainWindow.on("hide", () => notifyPowerState());

  mainWindow.on("close", (event) => {
    if (!isQuitting && config.minimizeToTray) {
      event.preventDefault();
      mainWindow.hide();
      notifyPowerState();
    }
  });
}

function destroyAllEdgeOverlays() {
  for (const win of edgeOverlays.values()) {
    if (!win.isDestroyed()) {
      win.destroy();
    }
  }
  edgeOverlays.clear();
}

function syncEdgeOverlays() {
  const shouldShow = Boolean(config.dspEnabled && config.edgeGlow?.enabled);
  if (!shouldShow) {
    destroyAllEdgeOverlays();
    return;
  }

  const displays = config.edgeGlow.multiMonitor ? screen.getAllDisplays() : [screen.getPrimaryDisplay()];
  const wantedIds = new Set(displays.map((d) => d.id));

  for (const [id, win] of edgeOverlays.entries()) {
    if (!wantedIds.has(id) || win.isDestroyed()) {
      if (!win.isDestroyed()) win.destroy();
      edgeOverlays.delete(id);
    }
  }

  for (const disp of displays) {
    const bounds = disp.bounds;
    let win = edgeOverlays.get(disp.id);
    if (!win || win.isDestroyed()) {
      win = new BrowserWindow({
        x: bounds.x,
        y: bounds.y,
        width: bounds.width,
        height: bounds.height,
        frame: false,
        transparent: true,
        backgroundColor: "#00000000",
        alwaysOnTop: true,
        skipTaskbar: true,
        focusable: false,
        resizable: false,
        movable: false,
        hasShadow: false,
        show: false,
        webPreferences: {
          preload: path.join(__dirname, "preload.cjs"),
          contextIsolation: true,
          nodeIntegration: false
        }
      });
      win.setAlwaysOnTop(true, "screen-saver");
      win.setIgnoreMouseEvents(true, { forward: true });
      win.loadFile(path.join(RENDERER_DIR, "edge-overlay.html"));
      win.once("ready-to-show", () => {
        if (!win.isDestroyed()) {
          win.webContents.send("equiliser:config-changed", config);
        }
      });
      edgeOverlays.set(disp.id, win);
    } else {
      win.setBounds(bounds);
    }
  }
}

function startSpectrumLoop() {
  if (spectrumTimer) clearInterval(spectrumTimer);
  spectrumTimer = setInterval(() => {
    const now = Date.now();
    const usePreview = previewFrame && now < previewExpiresAt;
    const frame = usePreview ? previewFrame : wasapi.getSpectrumFrame();
    const active = Boolean(frame && frame.isPlaying);

    if (config.dspEnabled && config.autoGenrePresetMode && active) {
      const nextPresetId = autoPresetTracker.evaluate(frame, config.activePresetId, now, config);
      if (nextPresetId) {
        applyPresetToConfig(nextPresetId, { keepAutoMode: true });
        broadcastConfig();
      }
    }

    const mainVisible = Boolean(mainWindow && !mainWindow.isDestroyed() && mainWindow.isVisible() && !mainWindow.isMinimized());
    if (mainVisible && (!config.pauseWhenIdle || active || usePreview)) {
      mainWindow.webContents.send("equiliser:spectrum-frame", frame);
    } else if (mainVisible && config.pauseWhenIdle && !active) {
      mainWindow.webContents.send("equiliser:spectrum-frame", { ...frame, isPlaying: false });
    }

    const edgeActive = Boolean(config.dspEnabled && config.edgeGlow?.enabled && (!config.pauseWhenIdle || active));
    for (const win of edgeOverlays.values()) {
      if (win.isDestroyed()) continue;
      if (edgeActive) {
        if (!win.isVisible()) win.showInactive();
        win.webContents.send("equiliser:spectrum-frame", frame);
      } else if (win.isVisible()) {
        win.hide();
      }
    }
  }, 33); // ~30 Hz IPC dispatch; zero work when idle/hidden
}

function registerIpcHandlers() {
  ipcMain.handle("equiliser:get-state", () => ({
    config,
    themes: APP_BACKGROUND_THEMES,
    visualizerStyles: VISUALIZER_STYLES,
    visualizerPalettes: VISUALIZER_PALETTES,
    edgeTriggerModes: EDGE_TRIGGER_MODES,
    edgeColorThemes: EDGE_COLOR_THEMES,
    devices: wasapi.listDevices(),
    nativeWasapi: wasapi.isNativeAvailable(),
    platform: process.platform
  }));

  ipcMain.handle("equiliser:update-config", (_e, partial) => {
    const deviceChanged = partial && typeof partial.selectedDeviceId === "string" && partial.selectedDeviceId !== config.selectedDeviceId;
    if (partial && partial.autoGenrePresetMode !== undefined) {
      autoPresetTracker.reset();
    }
    config = sanitizeWindowsConfig({ ...config, ...partial });
    if (deviceChanged) {
      wasapi.stopCapture();
      wasapi.startCapture(config.selectedDeviceId);
    }
    broadcastConfig();
    return config;
  });

  ipcMain.handle("equiliser:select-preset", (_e, presetId) => {
    applyPresetToConfig(presetId);
    broadcastConfig();
    return config;
  });

  ipcMain.handle("equiliser:import-autoeq", (_e, { rawText, fileName }) => {
    const preset = parseAutoEqProfile(rawText, fileName);
    const customPresets = [...(config.customPresets || []), preset];
    config = sanitizeWindowsConfig({ ...config, customPresets });
    applyPresetToConfig(preset.id);
    broadcastConfig();
    return { preset, config };
  });

  ipcMain.handle("equiliser:export-graphic-eq", () => {
    const active = allPresets().find((p) => p.id === config.activePresetId) || { bands: config.bands };
    return exportGraphicEqText({ ...active, bands: config.bands });
  });

  ipcMain.handle("equiliser:export-backup", () => JSON.stringify(createBackupPayload(config), null, 2));

  ipcMain.handle("equiliser:import-backup", (_e, rawJson) => {
    const merged = mergeBackupPayload(config, rawJson);
    config = sanitizeWindowsConfig({ ...config, ...merged });
    broadcastConfig();
    return config;
  });

  ipcMain.handle("equiliser:list-devices", () => wasapi.listDevices());

  ipcMain.handle("equiliser:list-app-sessions", () => wasapi.listAppSessions());

  ipcMain.handle("equiliser:set-app-session-volume", (_e, payload) => {
    const pid = Number(payload?.pid) || 0;
    const volume = Number(payload?.volume ?? 1.0);
    const muted = Boolean(payload?.muted);
    return wasapi.setAppSessionVolume(pid, volume, muted);
  });

  ipcMain.handle("equiliser:window-action", (_e, action) => {
    if (!mainWindow || mainWindow.isDestroyed()) return false;
    if (action === "minimize") mainWindow.minimize();
    else if (action === "maximize") {
      if (mainWindow.isMaximized()) mainWindow.unmaximize();
      else mainWindow.maximize();
    } else if (action === "close") {
      if (config.minimizeToTray) {
        mainWindow.hide();
        notifyPowerState();
      } else {
        isQuitting = true;
        app.quit();
      }
    }
    return true;
  });

  ipcMain.on("equiliser:preview-spectrum", (_e, frame) => {
    previewFrame = frame;
    previewExpiresAt = Date.now() + 250;
  });
}

app.on("second-instance", () => {
  showMainWindow();
});

function pushConfigToNative() {
  const autoProfile = getAutoEqProfile(config.autoEqProfileId);
  wasapi.updateDspConfig({
    ...config,
    autoEqGains: autoProfile ? autoProfile.bandGainsDb : new Array(10).fill(0)
  });
}

function registerGlobalHotkeys() {
  try {
    globalShortcut.unregisterAll();
    if (!config.globalHotkeys?.enabled) return;
    const hk = config.globalHotkeys;
    if (hk.toggleBypass) {
      globalShortcut.register(hk.toggleBypass, () => {
        config = sanitizeWindowsConfig({ ...config, dspEnabled: !config.dspEnabled });
        saveConfigToDisk();
        pushConfigToNative();
        if (mainWindow && !mainWindow.isDestroyed()) mainWindow.webContents.send("equiliser:config-changed", config);
      });
    }
    if (hk.toggleSurround) {
      globalShortcut.register(hk.toggleSurround, () => {
        config = sanitizeWindowsConfig({ ...config, binaural3dEnabled: !config.binaural3dEnabled });
        saveConfigToDisk();
        pushConfigToNative();
        if (mainWindow && !mainWindow.isDestroyed()) mainWindow.webContents.send("equiliser:config-changed", config);
      });
    }
    if (hk.toggleNightMode) {
      globalShortcut.register(hk.toggleNightMode, () => {
        config = sanitizeWindowsConfig({ ...config, nightModeEnabled: !config.nightModeEnabled });
        saveConfigToDisk();
        pushConfigToNative();
        if (mainWindow && !mainWindow.isDestroyed()) mainWindow.webContents.send("equiliser:config-changed", config);
      });
    }
    if (hk.cyclePreset) {
      globalShortcut.register(hk.cyclePreset, () => {
        const list = allPresets();
        if (list.length === 0) return;
        const idx = list.findIndex((p) => p.id === config.activePresetId);
        const next = list[(idx + 1) % list.length];
        applyPresetToConfig(next.id);
      });
    }
  } catch {
    // ignore unsupported shortcut strings in headless/test environments
  }
}

app.whenReady().then(() => {
  loadConfigFromDisk();
  registerIpcHandlers();
  createSplashWindow();
  createTray();
  createMainWindow();

  pushConfigToNative();
  wasapi.startCapture(config.selectedDeviceId);
  registerGlobalHotkeys();
  syncEdgeOverlays();
  startSpectrumLoop();

  screen.on("display-added", () => syncEdgeOverlays());
  screen.on("display-removed", () => syncEdgeOverlays());
  screen.on("display-metrics-changed", () => syncEdgeOverlays());

  powerMonitor.on("suspend", () => {
    wasapi.stopCapture();
    destroyAllEdgeOverlays();
  });
  powerMonitor.on("resume", () => {
    wasapi.startCapture(config.selectedDeviceId);
    syncEdgeOverlays();
  });
});

app.on("before-quit", () => {
  isQuitting = true;
  try {
    globalShortcut.unregisterAll();
  } catch {
    // ignore
  }
  if (spectrumTimer) {
    clearInterval(spectrumTimer);
    spectrumTimer = null;
  }
  wasapi.stopCapture();
  destroyAllEdgeOverlays();
  if (tray) {
    tray.destroy();
    tray = null;
  }
});

app.on("window-all-closed", () => {
  // Keep running in the Windows System Tray unless explicitly quit
  if (!config.minimizeToTray && process.platform !== "darwin") {
    app.quit();
  }
});
