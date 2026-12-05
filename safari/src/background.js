import { defaultConfig, sanitizeConfig } from "../shared/dsp_core.mjs";

const api = typeof browser !== "undefined" ? browser : chrome;

api.runtime.onInstalled.addListener(async () => {
  const stored = await api.storage.local.get("equiliser_config_v2_2");
  if (!stored || !stored.equiliser_config_v2_2) {
    await api.storage.local.set({ equiliser_config_v2_2: defaultConfig() });
  } else {
    await api.storage.local.set({ equiliser_config_v2_2: sanitizeConfig(stored.equiliser_config_v2_2) });
  }
});

api.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (msg && msg.type === "EQUILISER_BADGE_SYNC") {
    const enabled = Boolean(msg.dspEnabled);
    if (api.action && api.action.setBadgeText) {
      api.action.setBadgeText({ text: enabled ? "EQ" : "" });
      if (api.action.setBadgeBackgroundColor) {
        api.action.setBadgeBackgroundColor({ color: "#00D8A6" });
      }
    }
    sendResponse({ ok: true });
    return false;
  }
  return false;
});
