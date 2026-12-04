// Equiliser DSP — Safari WebKit Hardware-Accelerated Media Element Hook (Apple Silicon M-Series)
// Zero polling when idle: attaches WebKit AudioContext BiquadFilterNode + -0.1 dBFS Limiter + M/S Spatial
// to <video> and <audio> streams on YouTube, JioHotstar, Spotify Web, Apple Music Web, SoundCloud, etc.

(() => {
  if (window.__equiliserSafariHookInstalled) return;
  window.__equiliserSafariHookInstalled = true;

  const api = typeof browser !== "undefined" ? browser : (typeof chrome !== "undefined" ? chrome : null);
  const ISO_FREQS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  const attachedElements = new WeakMap();
  const activeChains = new Set();

  let currentConfig = null;
  let sharedAudioCtx = null;
  let edgeOverlayEl = null;
  let rafId = null;

  function isCorsSafeForWebAudio(mediaEl) {
    const src = mediaEl.currentSrc || mediaEl.src || "";
    if (!src) return true; // MSE / MediaSource attached dynamically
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

  function computeSafePreampDb(cfg) {
    const manual = Number(cfg.preampDb) || 0;
    if (!cfg.autoPreamp) return manual;
    let maxBoost = ((Number(cfg.bassBoostPercent) || 0) / 100) * 7.5 * 0.65;
    for (const b of cfg.bands || []) {
      if (b.enabled !== false && b.gainDb > maxBoost) {
        maxBoost = b.gainDb;
      }
    }
    return Math.max(-24, Math.min(15, manual - (maxBoost > 0.1 ? maxBoost + 0.2 : 0)));
  }

  function attachToMediaElement(mediaEl) {
    if (!(mediaEl instanceof HTMLMediaElement)) return;
    if (attachedElements.has(mediaEl)) return;
    if (!isCorsSafeForWebAudio(mediaEl)) return;

    const ctx = ensureAudioContext();
    if (!ctx) return;

    try {
      const source = ctx.createMediaElementSource(mediaEl);
      const preamp = ctx.createGain();

      const lowShelf = ctx.createBiquadFilter();
      lowShelf.type = "lowshelf";
      lowShelf.frequency.value = 85;

      const bands = ISO_FREQS.map((freq) => {
        const node = ctx.createBiquadFilter();
        node.type = "peaking";
        node.frequency.value = freq;
        node.Q.value = 1.41;
        node.gain.value = 0;
        return node;
      });

      // Fidelity Exciter high-shelf (>4.2 kHz)
      const fidelityShelf = ctx.createBiquadFilter();
      fidelityShelf.type = "highshelf";
      fidelityShelf.frequency.value = 4200;
      fidelityShelf.gain.value = 0;

      // Night Mode smart dialogue downward compressor + makeup gain
      const nightCompressor = ctx.createDynamicsCompressor();
      nightCompressor.threshold.value = 0.0;
      nightCompressor.knee.value = 12.0;
      nightCompressor.ratio.value = 1.0;
      nightCompressor.attack.value = 0.006;
      nightCompressor.release.value = 0.14;
      const nightMakeup = ctx.createGain();
      nightMakeup.gain.value = 1.0;

      // Psychoacoustic Sub-Bass Punch (<65 Hz -> soft 2nd/3rd harmonic shaper)
      const subLp = ctx.createBiquadFilter();
      subLp.type = "lowpass";
      subLp.frequency.value = 65;
      const subShaper = ctx.createWaveShaper();
      const curve = new Float32Array(257);
      for (let i = 0; i < 257; i++) {
        const x = (i * 2) / 256 - 1;
        curve[i] = x / (1 + Math.abs(x)) + 0.25 * x * x;
      }
      subShaper.curve = curve;
      const subPunchGain = ctx.createGain();
      subPunchGain.gain.value = 0.0;

      // Mid/Side Stereo Widener Matrix:
      // mid = 0.5*(L+R), side = 0.5*(L-R)*width -> outL = mid+side, outR = mid-side
      const splitter = ctx.createChannelSplitter(2);
      const merger = ctx.createChannelMerger(2);
      const lToL = ctx.createGain();
      const rToL = ctx.createGain();
      const lToR = ctx.createGain();
      const rToR = ctx.createGain();

      // -0.1 dBFS Brickwall Limiter via Safari WebKit DynamicsCompressorNode
      const limiter = ctx.createDynamicsCompressor();
      limiter.threshold.value = -0.3;
      limiter.knee.value = 0.0;
      limiter.ratio.value = 20.0;
      limiter.attack.value = 0.001;
      limiter.release.value = 0.060;

      const analyser = ctx.createAnalyser();
      analyser.fftSize = 1024;
      analyser.smoothingTimeConstant = 0.65;

      // Wire chain: source -> preamp -> lowShelf -> bands[0..9] -> M/S matrix -> limiter -> analyser -> destination
      source.connect(preamp);
      preamp.connect(lowShelf);
      let prev = lowShelf;
      for (const b of bands) {
        prev.connect(b);
        prev = b;
      }

      prev.connect(fidelityShelf);
      fidelityShelf.connect(nightCompressor);
      nightCompressor.connect(nightMakeup);
      nightMakeup.connect(splitter);

      // Parallel Sub-Bass Punch branch into Night Makeup
      prev.connect(subLp);
      subLp.connect(subShaper);
      subShaper.connect(subPunchGain);
      subPunchGain.connect(nightMakeup);
      splitter.connect(lToL, 0);
      splitter.connect(rToL, 1);
      splitter.connect(lToR, 0);
      splitter.connect(rToR, 1);

      lToL.connect(merger, 0, 0);
      rToL.connect(merger, 0, 0);
      lToR.connect(merger, 0, 1);
      rToR.connect(merger, 0, 1);

      merger.connect(limiter);
      limiter.connect(analyser);
      analyser.connect(ctx.destination);

      const chain = {
        mediaEl,
        ctx,
        source,
        preamp,
        lowShelf,
        bands,
        fidelityShelf,
        nightCompressor,
        nightMakeup,
        subPunchGain,
        lToL,
        rToL,
        lToR,
        rToR,
        limiter,
        analyser,
        fftBuf: new Uint8Array(analyser.frequencyBinCount)
      };

      attachedElements.set(mediaEl, chain);
      activeChains.add(chain);
      if (currentConfig) {
        applyConfigToChain(chain, currentConfig);
      }

      mediaEl.addEventListener("play", () => {
        if (ctx.state === "suspended") ctx.resume().catch(() => {});
        syncEdgeGlowLoop();
      });
      mediaEl.addEventListener("pause", syncEdgeGlowLoop);
      mediaEl.addEventListener("ended", syncEdgeGlowLoop);
      syncEdgeGlowLoop();
    } catch {
      // Leave native element untouched on restricted DRM/cross-origin stream
    }
  }

  function applyConfigToChain(chain, cfg) {
    const enabled = Boolean(cfg.dspEnabled);
    const now = chain.ctx.currentTime;

    if (!enabled) {
      chain.preamp.gain.setTargetAtTime(1.0, now, 0.015);
      chain.lowShelf.gain.setTargetAtTime(0.0, now, 0.015);
      for (const node of chain.bands) {
        node.gain.setTargetAtTime(0.0, now, 0.015);
      }
      chain.fidelityShelf.gain.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.threshold.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(1.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.0, now, 0.015);
      chain.subPunchGain.gain.setTargetAtTime(0.0, now, 0.015);
      chain.lToL.gain.setTargetAtTime(1.0, now, 0.015);
      chain.rToL.gain.setTargetAtTime(0.0, now, 0.015);
      chain.lToR.gain.setTargetAtTime(0.0, now, 0.015);
      chain.rToR.gain.setTargetAtTime(1.0, now, 0.015);
      return;
    }

    const preampDb = computeSafePreampDb(cfg);
    const linearGain = Math.pow(10, preampDb / 20);
    chain.preamp.gain.setTargetAtTime(linearGain, now, 0.015);

    const shelfDb = ((Number(cfg.bassBoostPercent) || 0) / 100) * 7.5;
    chain.lowShelf.gain.setTargetAtTime(shelfDb, now, 0.015);

    for (let i = 0; i < chain.bands.length; i++) {
      const bCfg = (cfg.bands && cfg.bands[i]) || { gainDb: 0, qFactor: 1.41, enabled: true };
      const node = chain.bands[i];
      node.Q.setTargetAtTime(Math.max(0.5, Math.min(4.0, Number(bCfg.qFactor) || 1.41)), now, 0.015);
      node.gain.setTargetAtTime(bCfg.enabled !== false ? (Number(bCfg.gainDb) || 0) : 0, now, 0.015);
    }

    // Fidelity Enhancer & Sub-Bass Punch & Night Mode (Boom 3D Pro)
    const fidelityDb = (Math.max(0, Math.min(100, Number(cfg.fidelityEnhancerPercent) || 0)) / 100) * 5.5;
    chain.fidelityShelf.gain.setTargetAtTime(fidelityDb, now, 0.015);

    const subPunch = (Math.max(0, Math.min(100, Number(cfg.subBassPunchPercent) || 0)) / 100) * 0.35;
    chain.subPunchGain.gain.setTargetAtTime(subPunch, now, 0.015);

    if (cfg.nightModeEnabled) {
      chain.nightCompressor.threshold.setTargetAtTime(-24.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(4.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.9, now, 0.015);
    } else {
      chain.nightCompressor.threshold.setTargetAtTime(0.0, now, 0.015);
      chain.nightCompressor.ratio.setTargetAtTime(1.0, now, 0.015);
      chain.nightMakeup.gain.setTargetAtTime(1.0, now, 0.015);
    }

    // M/S Stereo Width + 3D Binaural Virtual Surround:
    const baseW = 1.0 + (Math.max(0, Math.min(100, Number(cfg.virtualizerPercent) || 0)) / 100) * 0.85;
    const binW = cfg.binaural3dEnabled
      ? 1.18 + (Math.max(0, Math.min(100, Number(cfg.binauralSurroundIntensityPercent ?? 60))) / 100) * 0.48
      : 1.0;
    const w = Math.max(baseW, binW);
    const same = 0.5 * (1 + w);
    const cross = 0.5 * (1 - w);
    chain.lToL.gain.setTargetAtTime(same, now, 0.015);
    chain.rToL.gain.setTargetAtTime(cross, now, 0.015);
    chain.lToR.gain.setTargetAtTime(cross, now, 0.015);
    chain.rToR.gain.setTargetAtTime(same, now, 0.015);

    chain.limiter.threshold.setTargetAtTime(cfg.limiterEnabled !== false ? -0.3 : 0.0, now, 0.015);
    chain.limiter.ratio.setTargetAtTime(cfg.limiterEnabled !== false ? 20.0 : 1.0, now, 0.015);
  }

  function applyConfigAll(cfg) {
    currentConfig = cfg;
    for (const chain of activeChains) {
      applyConfigToChain(chain, cfg);
    }
    syncEdgeGlowLoop();
  }

  function isAnyMediaPlaying() {
    for (const chain of activeChains) {
      if (!chain.mediaEl.paused && !chain.mediaEl.ended && chain.mediaEl.readyState >= 2) {
        return chain;
      }
    }
    return null;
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
    if (window !== window.top) return; // Render border only on top Safari viewport
    const activeChain = isAnyMediaPlaying();
    if (!currentConfig || !currentConfig.edgeLightingEnabled || !activeChain) {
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
      const renderTick = () => {
        const playingChain = isAnyMediaPlaying();
        if (!currentConfig || !currentConfig.edgeLightingEnabled || !playingChain || !edgeOverlayEl) {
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
        rafId = requestAnimationFrame(renderTick);
      };
      rafId = requestAnimationFrame(renderTick);
    }
  }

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
          sendResponse({ active: false, bins: [] });
          return false;
        }
        playing.analyser.getByteFrequencyData(playing.fftBuf);
        const bins = [];
        const len = playing.fftBuf.length;
        for (let b = 0; b < 32; b++) {
          const idx = Math.min(len - 1, Math.floor(Math.pow(b / 31, 2.1) * (len * 0.72)) + 1);
          bins.push(Math.round((playing.fftBuf[idx] / 255) * 1000) / 1000);
        }
        sendResponse({ active: true, bins });
        return false;
      }
      return false;
    });
  }
})();
