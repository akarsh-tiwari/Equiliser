# Equiliser DSP v2 — System-Wide Android Equalizer, Live Visualizer & Edge Glow

Production-ready, rootless Android Audio DSP & 10-Band Parametric/Graphic Equalizer built with Kotlin, Jetpack Compose (Material 3 Pitch-Black `#000000` AMOLED UI), Android's `DynamicsProcessing` API, `Visualizer` FFT capture, and a hardware-accelerated system-wide **Reactive Screen Edge-Lighting Overlay** optimized for **Motorola Moto G82** (Android 12/13, 120Hz pOLED).

## Key Features

- **Stealth Background Persistence & 24/7 Battery Guard:**
  - **Stealth Notification Mode:** `IMPORTANCE_MIN` + `VISIBILITY_SECRET` silent foreground service channel with `setShowWhen(false)`, transparent minimal icon, and empty title/text so nothing intrusive appears in the status bar or notification shade while keeping DSP alive across YouTube, JioHotstar, Spotify, and Chrome.
  - One-tap `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` prompt to whitelist Equiliser from Motorola's background battery killer.
- **96-Band Synthesized Pre/Post EQ + 4-Band Multi-Band Compressor + `-0.1 dBFS` Limiter:**
  - Dual Audio Session Handling (`Session ID 0` Global Output Mix + dynamic per-player sessions).
  - 10 ISO Bands (`31 Hz–16 kHz`) with adjustable Gain (`-12.0 dB` to `+12.0 dB`) and Q-Factor (`0.50` to `4.00`), 4-band stereo Multi-Band Compressor, Auto-Preamp headroom compensation, `< 90 Hz` Sub-Bass Shelf, and Virtualizer.
- **16 Studio-Mastered Audiophile & Pro Presets + AutoEQ Import:**
  1. *Harman Over-Ear 2018 Reference*
  2. *Harman IE (In-Ear / TWS Master)*
  3. *Crinacle IEF Neutral + Sub-Bass Boost*
  4. *Sony WH-1000XM5 Warm Signature*
  5. *Apple AirPods Pro 2 Adaptive Curve*
  6. *Sennheiser HD600 / HD800S Soundstage*
  7. *Dolby Atmos Cinema Pro (Replacement)*
  8. *Pure Sub-Bass Cannon (Clean 808s)*
  9. *Punchy Club & EDM Festival*
  10. *Bollywood & Hindi Vocals Master*
  11. *Acoustic, Ghazal & Unplugged*
  12. *Lo-Fi Chill & Late Night (Fletcher-Munson)*
  13. *Podcast & Clear Speech*
  14. *Competitive Gaming (Footsteps & Directional)*
  15. *Rock & Metal Clarity*
  16. *Studio Flat Reference (0.0 dB)*
  - Unlimited custom presets, AutoEQ `.txt` (`GraphicEQ:` / APO) import, JSON backup/restore, and per-device auto-switching (**Bluetooth / Wired 3.5mm / Phone Speaker**).
- **8-Mode Live In-App Audio Visualizer:**
  - Real-time `Visualizer` FFT + Waveform capture (with seamless EQ-reactive pulse fallback when raw PCM capture is blocked): *Classic Spectrum Bars*, *Circular Radial Halo*, *Sub-Bass Earthquake Wave*, *Smooth Bezier Fluid Wave*, *Mirror Symmetrical Bars*, *Particle Starburst / Dots*, *Retro LED VU Matrix*, and *Minimalist Vocal Line* + Sensitivity, Speed, and 4 Color Palettes.
- **System-Wide Reactive Screen Edge-Lighting Overlay:**
  - Non-touchable `WindowManager` pOLED border overlay respecting Moto G82's corner radius and punch-hole cutout, driven by **Bass (`20–150 Hz`)** thickness/corner pulses and **Vocals (`1–8 kHz`)** side-edge shimmer ripples, with zero-battery auto-hide on silence.

## Building Debug APK

```bash
chmod +x gradlew
./gradlew assembleDebug --no-daemon
```

Generated APK:
`app/build/outputs/apk/debug/app-debug.apk`
