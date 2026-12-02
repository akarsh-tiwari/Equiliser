# Equiliser DSP v2.3.0 — macOS (M1–M4), Safari Web Audio & Android Universal Suite

A universal, battery-obsessed, **64-bit Audiophile Equalizer, 8-Mode Live Visualizer, and 4-Sided Reactive Edge-Lighting Suite** engineered across **macOS (Apple Silicon M1–M4)**, **Safari WebKit**, and **Android 9–15** with synchronized custom themes, 17 studio-mastered presets, and cross-platform JSON backup portability.

---

## Visual Tour (10 Automated UI & Architecture Captures)

| macOS Main EQ — AMOLED Pitch Black (`#000000`) | macOS Stats-Style Menu Bar Popover (Dock Hidden) |
| :---: | :---: |
| ![macOS Main Equalizer UI (AMOLED Black Theme)](docs/screenshots/01.png) | ![macOS Menu Bar Popover (Stats-style compact controller)](docs/screenshots/02.png) |
| **macOS Themes Picker & Frosted Translucent Glass** | **macOS Live Visualizer & 64-Bit Frequency Curve** |
| ![macOS Background Themes Switcher & Frosted Glass Theme](docs/screenshots/03.png) | ![macOS Live Visualizer & Frequency Response Curve](docs/screenshots/04.png) |
| **macOS Settings (`SMAppService` Login & App Nap)** | **Safari Extension Popup & Web Audio EQ** |
| ![macOS Settings (Menu Bar Mode & Launch at Login toggles)](docs/screenshots/05.png) | ![Safari Extension Popup & Web Audio EQ in action](docs/screenshots/06.png) |
| **Android Main 10-Band EQ & 17 Strong Presets** | **Android Themes Picker & Bar / Radial Visualizers** |
| ![Android Main EQ & Strong Presets Screen](docs/screenshots/07.png) | ![Android Background Themes & Multi-Style Visualizer (Bar & Circular)](docs/screenshots/08.png) |
| **Android 4-Sided Reactive Screen-Edge Lighting** | **Android Silent Background & Ultra-Low Battery Mode** |
| ![Android 4-Sided Reactive Screen-Edge Lighting](docs/screenshots/09.png) | ![Android Silent Background & Ultra-Low Battery Settings](docs/screenshots/10.png) |

---

## What's New in v2.3.0

### 1. 6 Custom Background Themes + Dynamic Accent Adaptation (macOS, Android & Safari)
Switch themes instantaneously with persistent storage across all platforms:
- **Pure AMOLED Pitch Black (`#000000`)** — zero-glow battery-saving surface for OLED phones & Dark Mac setups.
- **Frosted macOS Translucent Glass** — native `NSVisualEffectView` (`.behindWindow`) vibrancy on macOS and frosted cards across Safari & Android.
- **Midnight Cyberpunk Neon** — deep indigo-magenta radial gradient with neon cyber accents.
- **Warm Studio Amber / Vinyl Dark** — vacuum-tube gold & warm walnut dark aesthetic.
- **Minimalist Light / Clean Silver** — high-contrast Apple daylight silver interface with automatic status/navigation bar contrast.
- **Custom Gradient & Solid Color Picker** — choose custom top/solid background colors, secondary gradient stops, and accent colors via live color sliders / Mac `ColorPicker`.

All **EQ sliders, frequency response curves, 8-mode visualizers (`Match Background Theme`), and 4-sided reactive screen-edge glow sweeps (`Match Background Theme`)** automatically adapt their accent palette to match the selected theme.

### 2. macOS Apple Silicon (M1–M4 / M4 MacBook Air) Stats-Style Background & App Nap
- **Native 64-Bit Accelerate SIMD:** `vDSP_biquadD` double-precision biquad cascade + 1024-pt `vDSP_DFT` spectrum analyzer with zero Electron or Chromium runtime overhead.
- **Stats-Style Menu Bar & Auto-Hide Dock (Enabled by Default):** Closing the main window (`Cmd+W` or red close button) switches `NSApp.setActivationPolicy(.accessory)`, hiding the Dock icon while keeping the compact floating `MenuBarExtra(..., style: .window)` controller active in the top macOS Menu Bar.
- **Native Launch at Login (`SMAppService.mainApp`):** Toggle automatic startup on Mac boot directly from Settings or the Menu Bar popover.
- **Strict Apple App Nap Compliance:** Whenever audio playback stops or goes silent, `CoreAudioSystemEngine` releases its `ProcessInfo` latency activity token (`endActivity`) and `EquiliserStore` invalidates 60fps UI display timers—yielding **0.0% idle CPU & battery impact** on fanless M4 MacBook Air.

### 3. Android Silent Background Execution & Ultra-Low Battery Engine
- **Seamless Background Persistence Across Recents Swipe:** Configured by default (`Keep EQ Active After Closing from Recents`) so `DynamicsProcessing` stays attached across YouTube, Spotify, Chrome, and media sessions even after swiping Equiliser away from Recents.
- **Zero Status-Bar & Shade Notifications:** `POST_NOTIFICATIONS` is intentionally omitted from [AndroidManifest.xml](app/src/main/AndroidManifest.xml); active sessions use silent service startup or an `IMPORTANCE_NONE` channel (`equiliser_dsp_silent_none_channel`) with blank icon/strings so nothing appears in the notification bar.
- **Ultra-Low Battery Idle Suspend (`0.0%`):** Event-driven `AudioManager.AudioPlaybackCallback` immediately suspends `DynamicsProcessing`, `Virtualizer`, the hardware `Visualizer` loop, and 4-sided `WindowManager` overlays the moment audio pauses (`isMusicActive == false`)—eliminating background polling loops.

### 4. Safari Manifest V3 Web Audio Extension & Zero-Install Studio
- Hooks `<video>` and `<audio>` playback in Safari (`safari/extension/`) across YouTube, Spotify Web, Apple Music Web, JioHotstar, SoundCloud, and Twitch via WebKit hardware `BiquadFilterNode` + Mid/Side soundstage + `-0.1 dBFS` brickwall `DynamicsCompressorNode`, synced with all 6 Background Themes.

---

## 17 Cross-Platform Studio-Mastered Presets
Includes **MacBook Air M4 (4-Speaker Studio)**, **Harman Over-Ear 2018**, **Harman IE TWS**, **Crinacle IEF Neutral + Sub**, **Sony WH-1000XM5 Warm**, **AirPods Pro 2 Adaptive**, **Sennheiser HD600/HD800S Soundstage**, **Dolby Atmos Cinema Pro**, **Extreme Basshead 808**, **Club & EDM Festival**, **Bollywood & Hindi Vocals**, **Acoustic & Unplugged**, **Lo-Fi Late Night**, **Podcast & Clear Speech**, **Competitive Gaming**, **Rock & Metal Clarity**, and **Studio Flat Reference (0.0 dB)** — plus **AutoEQ `.txt`** (`GraphicEQ:` & EqualizerAPO) import and cross-platform JSON backup sync.

---

## Quick Start

### macOS Apple Silicon (M1 / M2 / M3 / M4 MacBook Air)
```bash
git clone https://github.com/akarsh-tiwari/Equiliser.git
cd Equiliser
chmod +x macos/scripts/install_m4_mac.sh
./macos/scripts/install_m4_mac.sh
```
Compiles natively with `-O` ARM64 `Accelerate` vDSP flags, bundles `/Applications/Equiliser DSP.app` with `ServiceManagement`, converts the Safari Web Extension project if full Xcode is present, and opens Equiliser DSP. *(Or open `safari/studio/index.html` directly in Safari for instant FLAC/ALAC/WAV/MP3 auditing.)*

### Android Build & Static Verification
```bash
# Android universal debug APK
chmod +x gradlew
./gradlew assembleDebug --no-daemon

# Cross-platform JS DSP tests & macOS/Safari/Screenshot parity check
node --test safari/tests/dsp_engine.test.mjs
python3 macos/scripts/verify_macos_sources.py
```
Generated APK: `app/build/outputs/apk/debug/app-debug.apk`
