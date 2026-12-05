import {
  ISO_FREQUENCIES,
  BUILT_IN_PRESETS,
  DEFAULT_Q,
  defaultConfig,
  sanitizeConfig,
  getAutoEqProfile,
  effectivePreampDb,
  SmartAutoPresetTracker
} from "../shared/dsp_core.mjs";

(() => {
  if (window.__equiliserSafariHookInstalled) return;
  window.__equiliserSafariHookInstalled = true;

  const api = typeof browser !== "undefined" ? browser : (typeof chrome !== "undefined" ? chrome : null);
  const attachedElements = new WeakMap();
  const activeChains = new Set();
  const autoTracker = new SmartAutoPresetTracker();

  let currentConfig = defaultConfig();
  let sharedAudioCtx = null;
  let edgeOverlayEl = null;
  let rafId = null;
  let autoEvalTimer = null;

  function makeSubShaperCurve() {
    const curve = new Float32Array(257);
    for (let i = 0; i < 257; i++) {
      const x = (i * 2) / 256 - 1;
      curve[i] = x / (1 + Math.abs(x)) + 0.25 * x * x;
    }
    return curve;
  }

  function makeExciterCurve() {
    const curve = new Float32Array(257);
    for (let i = 0; i < 257; i++) {
      const x = (i * 2) / 256 - 1;
      curve[i] = x + 0.35 * x * Math.abs(x);
    }
    return curve;
  }

  function makeCeilingCurve() {
    const ceiling = 0.988553;
    const curve = new Float32Array(513);
    for (let i = 0; i < 513; i++) {
      const x = (i * 2) / 512 - 1;
      if (Math.abs(x) <= 0.92) {
        curve[i] = x;
      } else {
        const s = x < 0 ? -1 : 1;
        const excess = Math.abs(x) - 0.92;
        curve[i] = s * Math.min(ceiling, 0.92 + (ceiling - 0.92) * Math.tanh(excess / 0.08));
      }
    }
    return curve;
  }

  const SUB_CURVE = makeSubShaperCurve();
  const EXCITER_CURVE = makeExciterCurve();
  const CEILING_CURVE = makeCeilingCurve();

  function isCorsSafeForWebAudio(mediaEl) {
    const src = mediaEl.currentSrc || mediaEl.src || "";
    if (!src) return true;
    if (src.startsWith("blob:") || src.startsWith("data:")) return true;
    if (mediaEl.crossOrigin) return true;
    try {
      const u = new URL(src, window.location.href);
      return u.origin === window.location.origin;
    } catch {
      return false;
    }
  }

  function ensureAudioContext() {
    if (!sharedAudioCtx) {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return null;
      sharedAudioCtx = new Ctx({ latencyHint: "interactive" });
    }
    if (sharedAudioCtx.state === "suspended") {
      sharedAudioCtx.resume().catch(() => {});
    }
    return sharedAudioCtx;
  }

  function resolveEffectiveConfigForPage(rawCfg) {
    const clean = sanitizeConfig(rawCfg);
    const host = (window.location && window.location.hostname) ? window.location.hostname.toLowerCase() : "";
    if (host && clean.siteProfileMemory && clean.siteProfileMemory[host]) {
      const mem = clean.siteProfileMemory[host];
      return sanitizeConfig({ ...clean, ...mem });
    }
    return clean;
  }

  function attachToMediaElement(mediaEl) {
    if (!(mediaEl instanceof HTMLMediaElement)) return;
    if (attachedElements.has(mediaEl)) return;
    if (!isCorsSafeForWebAudio(mediaEl)) return;

    const ctx = ensureAudioContext();
    if (!ctx) return;

    try {
      const source = ctx.createMediaElementSource(mediaEl);

      const preAnalyser = ctx.createAnalyser();
      preAnalyser.fftSize = 1024;
      preAnalyser.smoothingTimeConstant = 0.62;

      const autoEqBands = ISO_FREQUENCIES.map((freq) => {
        const node = ctx.createBiquadFilter();
        node.type = "peaking";
        node.frequency.value = freq;
        node.Q.value = DEFAULT_Q;
        node.gain.value = 0;
        return node;
      });

      const preamp = ctx.createGain();
      const lowShelf = ctx.createBiquadFilter();
      lowShelf.type = "lowshelf";
      lowShelf.frequency.value = 85;

      const bands = ISO_FREQUENCIES.map((freq) => {
        const node = ctx.createBiquadFilter();
        node.type = "peaking";
        node.frequency.value = freq;
        node.Q.value = DEFAULT_Q;
        node.gain.value = 0;
        return node;
      });

      const fidelityShelf = ctx.createBiquadFilter();
      fidelityShelf.type = "highshelf";
      fidelityShelf.frequency.value = 4200;
      fidelityShelf.gain.value = 0;

      const fidelityHp = ctx.createBiquadFilter();
      fidelityHp.type = "highpass";
      fidelityHp.frequency.value = 4200;
      const fidelityShaper = ctx.createWaveShaper();
      fidelityShaper.curve = EXCITER_CURVE;
      const fidelityGain = ctx.createGain();
      fidelityGain.gain.value = 0;

      const subLp = ctx.createBiquadFilter();
      subLp.type = "lowpass";
      subLp.frequency.value = 65;
      const subShaper = ctx.createWaveShaper();
      subShaper.curve = SUB_CURVE;
      const subDcHp = ctx.createBiquadFilter();
      subDcHp.type = "highpass";
      subDcHp.frequency.value = 38;
      const subPunchGain = ctx.createGain();
      subPunchGain.gain.value = 0;

      const sumBus = ctx.createGain();

      const nightCompressor = ctx.createDynamicsCompressor();
      nightCompressor.threshold.value = 0.0;
      nightCompressor.knee.value = 12.0;
      nightCompressor.ratio.value = 1.0;
      nightCompressor.attack.value = 0.006;
      nightCompressor.release.value = 0.14;
      const nightMakeup = ctx.createGain();
      nightMakeup.gain.value = 1.0;

      const splitter = ctx.createChannelSplitter(2);
      const merger = ctx.createChannelMerger(2);
      const lToL = ctx.createGain();
      const rToL = ctx.createGain();
      const lToR = ctx.createGain();
      const rToR = ctx.createGain();

      const crossDelayL = ctx.createDelay(0.05);
      const crossDelayR = ctx.createDelay(0.05);
      crossDelayL.delayTime.value = 0.00028;
      crossDelayR.delayTime.value = 0.00028;
      const crossLpL = ctx.createBiquadFilter();
      const crossLpR = ctx.createBiquadFilter();
      crossLpL.type = "lowpass";
      crossLpR.type = "lowpass";
      crossLpL.frequency.value = 950;
      crossLpR.frequency.value = 950;
      const crossGainL = ctx.createGain();
      const crossGainR = ctx.createGain();
      crossGainL.gain.value = 0;
      crossGainR.gain.value = 0;

      const roomDelayL = ctx.createDelay(0.05);
      const roomDelayR = ctx.createDelay(0.05);
      roomDelayL.delayTime.value = 0.011;
      roomDelayR.delayTime.value = 0.014;
      const roomGainL = ctx.createGain();
      const roomGainR = ctx.createGain();
      roomGainL.gain.value = 0;
      roomGainR.gain.value = 0;

      const panner = ctx.createStereoPanner ? ctx.createStereoPanner() : null;
      let orbitLfo = null;
      let orbitDepthGain = null;
      if (panner) {
        orbitLfo = ctx.createOscillator();
        orbitLfo.type = "sine";
        orbitLfo.frequency.value = 0.14;
        orbitDepthGain = ctx.createGain();
        orbitDepthGain.gain.value = 0;
        orbitLfo.connect(orbitDepthGain);
        orbitDepthGain.connect(panner.pan);
        orbitLfo.start();
      }

      const limiter = ctx.createDynamicsCompressor();
      limiter.threshold.value = -0.15;
      limiter.knee.value = 0.0;
      limiter.ratio.value = 20.0;
      limiter.attack.value = 0.001;
      limiter.release.value = 0.060;

      const ceilingClipper = ctx.createWaveShaper();
      ceilingClipper.curve = CEILING_CURVE;

      const analyser = ctx.createAnalyser();
      analyser.fftSize = 1024;
      analyser.smoothingTimeConstant = 0.65;

      source.connect(preAnalyser);
      preAnalyser.connect(preamp);

      let prev = preamp;
      for (const ab of autoEqBands) {
        prev.connect(ab);
        prev = ab;
      }
      prev.connect(lowShelf);
      prev = lowShelf;
      for (const b of bands) {
        prev.connect(b);
        prev = b;
      }

      prev.connect(fidelityShelf);
      fidelityShelf.connect(sumBus);

      prev.connect(fidelityHp);
      fidelityHp.connect(fidelityShaper);
      fidelityShaper.connect(fidelityGain);
      fidelityGain.connect(sumBus);

      prev.connect(subLp);
      subLp.connect(subShaper);
      subShaper.connect(subDcHp);
      subDcHp.connect(subPunchGain);
      subPunchGain.connect(sumBus);

      sumBus.connect(nightCompressor);
      nightCompressor.connect(nightMakeup);
      nightMakeup.connect(splitter);

      splitter.connect(lToL, 0);
      splitter.connect(rToL, 1);
      splitter.connect(lToR, 0);
      splitter.connect(rToR, 1);
      lToL.connect(merger, 0, 0);
      rToL.connect(merger, 0, 0);
      lToR.connect(merger, 0, 1);
      rToR.connect(merger, 0, 1);

      splitter.connect(crossDelayR, 1);
      crossDelayR.connect(crossLpL);
      crossLpL.connect(crossGainL);
      crossGainL.connect(merger, 0, 0);

      splitter.connect(crossDelayL, 0);
      crossDelayL.connect(crossLpR);
      crossLpR.connect(crossGainR);
      crossGainR.connect(merger, 0, 1);

      splitter.connect(roomDelayL, 1);
      roomDelayL.connect(roomGainL);
      roomGainL.connect(merger, 0, 0);

      splitter.connect(roomDelayR, 0);
      roomDelayR.connect(roomGainR);
      roomGainR.connect(merger, 0, 1);

      if (panner) {
        merger.connect(panner);
        panner.connect(limiter);
      } else {
        merger.connect(limiter);
      }
      limiter.connect(ceilingClipper);
      ceilingClipper.connect(analyser);
      analyser.connect(ctx.destination);

      const chain = {
        mediaEl,
        ctx,
        source,
        preAnalyser,
        preFftBuf: new Uint8Array(preAnalyser.frequencyBinCount),
        preTimeBuf: new Float32Array(preAnalyser.fftSize),
        autoEqBands,
        preamp,
        lowShelf,
        bands,
        fidelityShelf,
        fidelityGain,
        subPunchGain,
        nightCompressor,
        nightMakeup,
        lToL,
        rToL,
        lToR,
        rToR,
        crossGainL,
        crossGainR,
        roomDelayL,
        roomDelayR,
        roomGainL,
        roomGainR,
        panner,
        orbitLfo,
        orbitDepthGain,
        limiter,
        analyser,
        fftBuf: new Uint8Array(analyser.frequencyBinCount)
      };

      attachedElements.set(mediaEl, chain);
      activeChains.add(chain);
      applyConfigToChain(chain, resolveEffectiveConfigForPage(currentConfig));

      mediaEl.addEventListener("play", () => {
        if (ctx.state === "suspended") ctx.resume().catch(() => {});
        syncEdgeGlowLoop();
        syncAutoEvalLoop();
      });
      mediaEl.addEventListener("pause", () => {
        syncEdgeGlowLoop();
        syncAutoEvalLoop();
      });
      mediaEl.addEventListener("ended", () => {
        syncEdgeGlowLoop();
        syncAutoEvalLoop();
      });
      syncEdgeGlowLoop();
      syncAutoEvalLoop();
    } catch {
      return;
    }
  }

  function applyConfigToChain(chain, cfg) {
    const enabled = Boolean(cfg.dspEnabled);
    const now = chain.ctx.currentTime;

    if (!enabled) {
      chain.preamp.gain.setTargetAtTime(1.0, now, 0.015);
      chain.lowShelf.gain.setTargetAtTime(0.0, now, 0.015);
      for (const ab of chain.autoEqBands) ab.gain.setTargetAtTime(0.0, now, 0.015);
      for (const node of chain.bands) node.gain.setTargetAtTime(0.0, now, 0.015);
      chain.fidelityShelf.gain.setTargetAtTime(0.0, now, 0.015);
      chain.fidelityGain.gain.setTargetAtTime(0.0, now, 0.015);
      chain.subPunchGain.gain.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.threshold.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(1.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.0, now, 0.015);
      chain.lToL.gain.setTargetAtTime(1.0, now, 0.015);
      chain.rToL.gain.setTargetAtTime(0.0, now, 0.015);
      chain.lToR.gain.setTargetAtTime(0.0, now, 0.015);
      chain.rToR.gain.setTargetAtTime(1.0, now, 0.015);
      chain.crossGainL.gain.setTargetAtTime(0.0, now, 0.015);
      chain.crossGainR.gain.setTargetAtTime(0.0, now, 0.015);
      chain.roomGainL.gain.setTargetAtTime(0.0, now, 0.015);
      chain.roomGainR.gain.setTargetAtTime(0.0, now, 0.015);
      if (chain.panner && chain.orbitDepthGain) {
        chain.panner.pan.setTargetAtTime(0.0, now, 0.015);
        chain.orbitDepthGain.gain.setTargetAtTime(0.0, now, 0.015);
      }
      return;
    }

    const autoProfile = getAutoEqProfile(cfg.autoEqProfileId);
    for (let i = 0; i < chain.autoEqBands.length; i++) {
      const g = autoProfile && Array.isArray(autoProfile.bandGainsDb) ? (Number(autoProfile.bandGainsDb[i]) || 0) : 0;
      chain.autoEqBands[i].gain.setTargetAtTime(g, now, 0.015);
    }

    const preampDb = effectivePreampDb(
      cfg.preampDb,
      cfg.autoPreamp,
      cfg.bands,
      cfg.bassBoostPercent,
      cfg.autoEqProfileId
    );
    chain.preamp.gain.setTargetAtTime(Math.pow(10, preampDb / 20), now, 0.015);

    const shelfDb = ((Number(cfg.bassBoostPercent) || 0) / 100) * 7.5;
    chain.lowShelf.gain.setTargetAtTime(shelfDb, now, 0.015);

    for (let i = 0; i < chain.bands.length; i++) {
      const bCfg = (cfg.bands && cfg.bands[i]) || { gainDb: 0, qFactor: DEFAULT_Q, enabled: true };
      const node = chain.bands[i];
      node.Q.setTargetAtTime(Math.max(0.5, Math.min(4.0, Number(bCfg.qFactor) || DEFAULT_Q)), now, 0.015);
      node.gain.setTargetAtTime(bCfg.enabled !== false ? (Number(bCfg.gainDb) || 0) : 0, now, 0.015);
    }

    const fidNorm = Math.max(0, Math.min(100, Number(cfg.fidelityEnhancerPercent) || 0)) / 100;
    chain.fidelityShelf.gain.setTargetAtTime(fidNorm * 4.5, now, 0.015);
    chain.fidelityGain.gain.setTargetAtTime(fidNorm * 0.24, now, 0.015);

    const subNorm = Math.max(0, Math.min(100, Number(cfg.subBassPunchPercent) || 0)) / 100;
    chain.subPunchGain.gain.setTargetAtTime(subNorm * 0.38, now, 0.015);

    if (cfg.nightModeEnabled) {
      chain.nightCompressor.threshold.setTargetAtTime(-24.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(4.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.95, now, 0.015);
    } else {
      chain.nightCompressor.threshold.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(1.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.0, now, 0.015);
    }

    const surroundMix = cfg.binaural3dEnabled
      ? Math.max(0, Math.min(100, Number(cfg.binauralSurroundIntensityPercent ?? 60))) / 100
      : 0;
    const roomNorm = Math.max(0, Math.min(100, Number(cfg.binauralRoomSizePercent ?? 40))) / 100;
    const baseW = 1.0 + (Math.max(0, Math.min(100, Number(cfg.virtualizerPercent) || 0)) / 100) * 0.85;
    const binW = cfg.binaural3dEnabled ? 1.18 + surroundMix * 0.48 : 1.0;
    const w = Math.max(baseW, binW);
    const same = 0.5 * (1 + w);
    const cross = 0.5 * (1 - w);
    chain.lToL.gain.setTargetAtTime(same, now, 0.015);
    chain.rToL.gain.setTargetAtTime(cross, now, 0.015);
    chain.lToR.gain.setTargetAtTime(cross, now, 0.015);
    chain.rToR.gain.setTargetAtTime(same, now, 0.015);

    chain.crossGainL.gain.setTargetAtTime(0.22 * surroundMix, now, 0.015);
    chain.crossGainR.gain.setTargetAtTime(0.22 * surroundMix, now, 0.015);
    const baseRoomSec = 0.003 + roomNorm * 0.021;
    chain.roomDelayL.delayTime.setTargetAtTime(baseRoomSec, now, 0.02);
    chain.roomDelayR.delayTime.setTargetAtTime(Math.min(0.048, baseRoomSec * 1.25), now, 0.02);
    const roomGain = 0.16 * (0.4 + 0.6 * roomNorm) * surroundMix;
    chain.roomGainL.gain.setTargetAtTime(roomGain, now, 0.015);
    chain.roomGainR.gain.setTargetAtTime(roomGain, now, 0.015);

    if (chain.panner && chain.orbitLfo && chain.orbitDepthGain) {
      const bal = Math.max(-1, Math.min(1, (Number(cfg.stereoBalance) || 0) / 100));
      chain.panner.pan.setTargetAtTime(bal, now, 0.02);
      if (cfg.orbit3dEnabled) {
        const speed = Math.max(0.05, Math.min(0.5, Number(cfg.orbit3dSpeedHz) || 0.14));
        const depth = Math.max(0, Math.min(1, (Number(cfg.orbit3dDepthPercent) || 80) / 100)) * (1 - Math.abs(bal) * 0.5);
        chain.orbitLfo.frequency.setTargetAtTime(speed, now, 0.02);
        chain.orbitDepthGain.gain.setTargetAtTime(depth, now, 0.02);
      } else {
        chain.orbitDepthGain.gain.setTargetAtTime(0.0, now, 0.02);
      }
    }

    chain.limiter.threshold.setTargetAtTime(cfg.limiterEnabled !== false ? -0.15 : 0.0, now, 0.015);
    chain.limiter.ratio.setTargetAtTime(cfg.limiterEnabled !== false ? 20.0 : 1.0, now, 0.015);
  }

  function applyConfigAll(rawCfg) {
    currentConfig = sanitizeConfig(rawCfg);
    const pageCfg = resolveEffectiveConfigForPage(currentConfig);
    for (const chain of activeChains) {
      applyConfigToChain(chain, pageCfg);
    }
    syncEdgeGlowLoop();
    syncAutoEvalLoop();
  }

  function isAnyMediaPlaying() {
    for (const chain of activeChains) {
      if (!chain.mediaEl.paused && !chain.mediaEl.ended && chain.mediaEl.readyState >= 2) {
        return chain;
      }
    }
    return null;
  }

  function extractBinsFromAnalyser(analyser, buf) {
    analyser.getByteFrequencyData(buf);
    const bins = new Array(32);
    const len = buf.length;
    for (let b = 0; b < 32; b++) {
      const idx = Math.min(len - 1, Math.floor(Math.pow(b / 31, 2.1) * (len * 0.72)) + 1);
      bins[b] = Math.round((buf[idx] / 255) * 1000) / 1000;
    }
    return bins;
  }

  function syncAutoEvalLoop() {
    const playing = isAnyMediaPlaying();
    if (document.hidden || !currentConfig.dspEnabled || !currentConfig.autoGenrePresetMode || !playing) {
      if (autoEvalTimer !== null) {
        clearInterval(autoEvalTimer);
        autoEvalTimer = null;
      }
      if (!playing) autoTracker.reset();
      return;
    }
    if (autoEvalTimer !== null) return;
    autoEvalTimer = setInterval(() => {
      const active = isAnyMediaPlaying();
      if (document.hidden || !active || !currentConfig.dspEnabled || !currentConfig.autoGenrePresetMode) {
        clearInterval(autoEvalTimer);
        autoEvalTimer = null;
        return;
      }
      active.preAnalyser.getFloatTimeDomainData(active.preTimeBuf);
      const matchedId = autoTracker.evaluate(
        { pcm: active.preTimeBuf, sampleRate: active.ctx.sampleRate || 48000 },
        currentConfig.activePresetId
      );
      if (matchedId) {
        const preset = BUILT_IN_PRESETS.find((p) => p.id === matchedId);
        if (preset) {
          currentConfig = sanitizeConfig({
            ...currentConfig,
            activePresetId: preset.id,
            isModifiedFromPreset: false,
            bands: preset.bands.map((b) => ({ ...b })),
            preampDb: preset.preampDb,
            autoPreamp: preset.autoPreamp,
            bassBoostPercent: preset.bassBoostPercent,
            virtualizerPercent: preset.virtualizerPercent,
            limiterEnabled: preset.limiterEnabled,
            stageMode: preset.stageMode
          });
          applyConfigAll(currentConfig);
          if (api && api.storage && api.storage.local) {
            api.storage.local.set({ equiliser_config_v2_2: currentConfig }).catch(() => {});
          }
        }
      }
    }, 800);
  }

  function detachEdgeOverlay() {
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
    if (edgeOverlayEl && edgeOverlayEl.parentNode) {
      edgeOverlayEl.parentNode.removeChild(edgeOverlayEl);
    }
    edgeOverlayEl = null;
  }

  function syncEdgeGlowLoop() {
    if (window !== window.top) return;
    const activeChain = isAnyMediaPlaying();
    if (document.hidden || !currentConfig || !currentConfig.edgeLightingEnabled || !activeChain) {
      detachEdgeOverlay();
      return;
    }

    if (!edgeOverlayEl) {
      edgeOverlayEl = document.createElement("div");
      edgeOverlayEl.style.cssText = [
        "position:fixed",
        "inset:0",
        "pointer-events:none",
        "z-index:2147483647",
        "border-radius:14px",
        "box-sizing:border-box",
        "transition:opacity 120ms linear",
        "will-change:box-shadow,opacity"
      ].join(";");
      document.documentElement.appendChild(edgeOverlayEl);
    }

    if (rafId === null) {
      let silentFrames = 0;
      const renderTick = () => {
        const playingChain = isAnyMediaPlaying();
        if (document.hidden || !currentConfig || !currentConfig.edgeLightingEnabled || !playingChain || !edgeOverlayEl) {
          detachEdgeOverlay();
          return;
        }
        playingChain.analyser.getByteFrequencyData(playingChain.fftBuf);
        let bassSum = 0;
        for (let i = 1; i <= 8; i++) bassSum += playingChain.fftBuf[i];
        const bass = Math.min(1, bassSum / (8 * 235));
        let vocalSum = 0;
        for (let i = 20; i <= 75; i++) vocalSum += playingChain.fftBuf[i];
        const vocal = Math.min(1, vocalSum / (56 * 210));
        const energy = Math.max(bass, vocal);

        if (energy < 0.008) {
          silentFrames += 1;
          if (silentFrames === 15) {
            edgeOverlayEl.style.boxShadow = "none";
          }
          if (silentFrames > 45) {
            // Audio is silent: pause 60fps rAF to save battery; resume on next timeupdate/play
            rafId = null;
            playingChain.mediaEl.addEventListener("timeupdate", () => syncEdgeGlowLoop(), { once: true });
            return;
          }
        } else {
          silentFrames = 0;
          const spread = Math.round(8 + bass * 22);
          const blur = Math.round(14 + bass * 28);
          const alpha = (0.28 + energy * 0.65).toFixed(2);
          const color = currentConfig.edgeColorTheme === "BASS_RED_GOLD"
            ? `rgba(255, 82, 32, ${alpha})`
            : currentConfig.edgeColorTheme === "RGB_SPECTRUM"
            ? `rgba(176, 78, 255, ${alpha})`
            : currentConfig.backgroundTheme === "MIDNIGHT_CYBERPUNK_NEON"
            ? `rgba(255, 46, 147, ${alpha})`
            : currentConfig.backgroundTheme === "WARM_STUDIO_AMBER"
            ? `rgba(255, 179, 0, ${alpha})`
            : currentConfig.backgroundTheme === "MINIMALIST_LIGHT_SILVER"
            ? `rgba(0, 102, 229, ${alpha})`
            : `rgba(0, 229, 255, ${alpha})`;

          edgeOverlayEl.style.boxShadow = `inset 0 0 ${blur}px ${spread}px ${color}`;
        }
        rafId = requestAnimationFrame(renderTick);
      };
      rafId = requestAnimationFrame(renderTick);
    }
  }

  document.addEventListener("visibilitychange", () => {
    syncEdgeGlowLoop();
    syncAutoEvalLoop();
  });

  function scanMediaElements() {
    const mediaNodes = document.querySelectorAll("video, audio");
    mediaNodes.forEach((el) => {
      if (!el.paused) {
        attachToMediaElement(el);
      } else {
        el.addEventListener("play", () => attachToMediaElement(el), { once: true });
      }
    });
  }

  document.addEventListener(
    "play",
    (e) => {
      if (e.target instanceof HTMLMediaElement) {
        attachToMediaElement(e.target);
      }
    },
    true
  );

  const observer = new MutationObserver(() => scanMediaElements());
  if (document.documentElement) {
    observer.observe(document.documentElement, { childList: true, subtree: true });
  }
  scanMediaElements();

  if (api && api.storage && api.storage.local) {
    api.storage.local.get("equiliser_config_v2_2").then((res) => {
      if (res && res.equiliser_config_v2_2) {
        applyConfigAll(res.equiliser_config_v2_2);
      }
    }).catch(() => {});

    api.storage.onChanged.addListener((changes) => {
      if (changes.equiliser_config_v2_2 && changes.equiliser_config_v2_2.newValue) {
        applyConfigAll(changes.equiliser_config_v2_2.newValue);
      }
    });
  }

  if (api && api.runtime && api.runtime.onMessage) {
    api.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
      if (msg && msg.type === "EQUILISER_GET_TAB_SPECTRUM") {
        const playing = isAnyMediaPlaying();
        if (!playing) {
          sendResponse({ active: false, bins: [], hostname: window.location.hostname || "" });
          return false;
        }
        const bins = extractBinsFromAnalyser(playing.analyser, playing.fftBuf);
        sendResponse({ active: true, bins, hostname: window.location.hostname || "" });
        return false;
      }
      return false;
    });
  }
})();
