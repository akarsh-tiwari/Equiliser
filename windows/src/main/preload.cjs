const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("equiliserApi", {
  getInitialState: () => ipcRenderer.invoke("equiliser:get-state"),
  updateConfig: (partialOrFull) => ipcRenderer.invoke("equiliser:update-config", partialOrFull),
  selectPreset: (presetId) => ipcRenderer.invoke("equiliser:select-preset", presetId),
  importAutoEq: (rawText, fileName) => ipcRenderer.invoke("equiliser:import-autoeq", { rawText, fileName }),
  exportGraphicEq: () => ipcRenderer.invoke("equiliser:export-graphic-eq"),
  exportBackupJson: () => ipcRenderer.invoke("equiliser:export-backup"),
  importBackupJson: (rawJson) => ipcRenderer.invoke("equiliser:import-backup", rawJson),
  listAudioDevices: () => ipcRenderer.invoke("equiliser:list-devices"),
  listAppSessions: () => ipcRenderer.invoke("equiliser:list-app-sessions"),
  setAppSessionVolume: (pid, volume, muted) => ipcRenderer.invoke("equiliser:set-app-session-volume", { pid, volume, muted }),
  setWindowAction: (action) => ipcRenderer.invoke("equiliser:window-action", action),
  reportPreviewAudio: (frame) => ipcRenderer.send("equiliser:preview-spectrum", frame),
  onConfigChanged: (cb) => {
    const handler = (_e, cfg) => cb(cfg);
    ipcRenderer.on("equiliser:config-changed", handler);
    return () => ipcRenderer.removeListener("equiliser:config-changed", handler);
  },
  onSpectrumFrame: (cb) => {
    const handler = (_e, frame) => cb(frame);
    ipcRenderer.on("equiliser:spectrum-frame", handler);
    return () => ipcRenderer.removeListener("equiliser:spectrum-frame", handler);
  },
  onPowerState: (cb) => {
    const handler = (_e, state) => cb(state);
    ipcRenderer.on("equiliser:power-state", handler);
    return () => ipcRenderer.removeListener("equiliser:power-state", handler);
  }
});
