import { computeEffectivePreampDb } from "../shared/dsp-core.mjs";

export class AudioPreviewController {
  constructor(onSpectrumFrame) {
    this.onSpectrumFrame = onSpectrumFrame;
    this.ctx = null;
    this.popBuffer = null;
    this.previewBuffer = null;
    this.previewSource = null;
    this.filters = [];
    this.preampNode = null;
    this.bassNode = null;
    this.pannerNode = null;
    this.orbitLfo = null;
    this.orbitDepthGain = null;
    this.limiterNode = null;
    this.analyser = null;
    this.isPreviewing = false;
    this.rafId = null;
  }

  async ensureContext() {
    if (!this.ctx) {
      this.ctx = new AudioContext();
      this.preampNode = this.ctx.createGain();
      this.bassNode = this.ctx.createBiquadFilter();
      this.bassNode.type = "lowshelf";
      this.bassNode.frequency.value = 85;

      const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
      this.filters = freqs.map((f) => {
        const node = this.ctx.createBiquadFilter();
        node.type = "peaking";
        node.frequency.value = f;
        node.Q.value = 1.41;
        node.gain.value = 0;
        return node;
      });

      this.pannerNode = this.ctx.createStereoPanner();
      this.orbitLfo = this.ctx.createOscillator();
      this.orbitLfo.type = "sine";
      this.orbitLfo.frequency.value = 0.14;
      this.orbitDepthGain = this.ctx.createGain();
      this.orbitDepthGain.gain.value = 0;
      this.orbitLfo.connect(this.orbitDepthGain);
      this.orbitDepthGain.connect(this.pannerNode.pan);
      this.orbitLfo.start();

      this.limiterNode = this.ctx.createDynamicsCompressor();
      this.limiterNode.threshold.value = -0.5;
      this.limiterNode.knee.value = 0;
      this.limiterNode.ratio.value = 20;
      this.limiterNode.attack.value = 0.002;
      this.limiterNode.release.value = 0.05;

      this.analyser = this.ctx.createAnalyser();
      this.analyser.fftSize = 256;

      let prev = this.preampNode;
      prev.connect(this.bassNode);
      prev = this.bassNode;
      for (const f of this.filters) {
        prev.connect(f);
        prev = f;
      }
      prev.connect(this.pannerNode);
      this.pannerNode.connect(this.limiterNode);
      this.limiterNode.connect(this.analyser);
      this.analyser.connect(this.ctx.destination);
    }
    if (this.ctx.state === "suspended") {
      await this.ctx.resume();
    }
  }

  async loadAssetBuffer(relativeUrl) {
    const res = await fetch(relativeUrl);
    const arr = await res.arrayBuffer();
    return await this.ctx.decodeAudioData(arr);
  }

  async playPop(enabled) {
    if (!enabled) return;
    try {
      await this.ensureContext();
      if (!this.popBuffer) {
        this.popBuffer = await this.loadAssetBuffer("../../assets/ui_pop.ogg");
      }
      const src = this.ctx.createBufferSource();
      const gain = this.ctx.createGain();
      gain.gain.value = 0.35;
      src.buffer = this.popBuffer;
      src.connect(gain);
      gain.connect(this.ctx.destination);
      src.start();
    } catch {
      // ignore audio decode error
    }
  }

  applyConfig(cfg) {
    if (!this.ctx || !this.preampNode) return;
    const now = this.ctx.currentTime;
    if (!cfg.dspEnabled) {
      this.preampNode.gain.setTargetAtTime(1.0, now, 0.015);
      this.bassNode.gain.setTargetAtTime(0, now, 0.015);
      for (const f of this.filters) f.gain.setTargetAtTime(0, now, 0.015);
      return;
    }
    const preampDb = computeEffectivePreampDb(cfg);
    this.preampNode.gain.setTargetAtTime(Math.pow(10, preampDb / 20), now, 0.015);
    this.bassNode.gain.setTargetAtTime(((cfg.bassBoostPercent || 0) / 100) * 9, now, 0.015);
    if (this.pannerNode && this.orbitLfo && this.orbitDepthGain) {
      const bal = Math.max(-1, Math.min(1, (cfg.stereoBalance || 0) / 100));
      this.pannerNode.pan.setTargetAtTime(bal, now, 0.02);
      this.orbitLfo.frequency.setTargetAtTime(Math.max(0.05, Math.min(0.5, cfg.orbit3dSpeedHz || 0.14)), now, 0.02);
      const depth = cfg.orbit3dEnabled ? Math.max(0.15, Math.min(1, (cfg.orbit3dDepthPercent || 80) / 100)) : 0;
      this.orbitDepthGain.gain.setTargetAtTime(depth, now, 0.02);
    }
    (cfg.bands || []).forEach((b, idx) => {
      if (this.filters[idx]) {
        this.filters[idx].gain.setTargetAtTime(b.enabled ? b.gainDb : 0, now, 0.015);
        this.filters[idx].Q.setTargetAtTime(b.qFactor || 1.41, now, 0.015);
      }
    });
  }

  async togglePreview(cfg, onStateChange) {
    if (this.isPreviewing) {
      this.stopPreview(onStateChange);
      return;
    }
    try {
      await this.ensureContext();
      this.applyConfig(cfg);
      if (!this.previewBuffer) {
        this.previewBuffer = await this.loadAssetBuffer("../../assets/preset_preview_sample.ogg");
      }
      const src = this.ctx.createBufferSource();
      src.buffer = this.previewBuffer;
      src.loop = true;
      src.connect(this.preampNode);
      src.start();
      this.previewSource = src;
      this.isPreviewing = true;
      onStateChange?.(true);
      this.pumpPreviewSpectrum();
    } catch {
      this.stopPreview(onStateChange);
    }
  }

  stopPreview(onStateChange) {
    if (this.previewSource) {
      try {
        this.previewSource.stop();
        this.previewSource.disconnect();
      } catch {
        // ignore
      }
      this.previewSource = null;
    }
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
    this.isPreviewing = false;
    onStateChange?.(false);
  }

  pumpPreviewSpectrum() {
    if (!this.isPreviewing || !this.analyser) return;
    const data = new Uint8Array(this.analyser.frequencyBinCount);
    this.analyser.getByteFrequencyData(data);
    const bins = [];
    for (let i = 0; i < 32; i++) {
      const idx = Math.min(data.length - 1, Math.floor((i / 32) * (data.length * 0.7)));
      bins.push(data[idx] / 255);
    }
    const bassEnergy = (bins[0] + bins[1] + bins[2] + bins[3]) / 4;
    const vocalEnergy = (bins[10] + bins[12] + bins[14] + bins[16]) / 4;
    const frame = {
      bins,
      bassEnergy,
      vocalEnergy,
      rmsDbfs: -18,
      isPlaying: true,
      sampleRate: this.ctx.sampleRate,
      channels: 2
    };
    this.onSpectrumFrame?.(frame);
    this.rafId = requestAnimationFrame(() => this.pumpPreviewSpectrum());
  }
}
