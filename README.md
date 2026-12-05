<div align="center">

![Equiliser Pro Banner](docs/assets/hero-banner.png)

<img src="docs/assets/app-icon.png" alt="Equiliser Pro Icon" width="84" />

# Equiliser Pro v1.0.0 — 4-Platform Audiophile DSP Suite

**Driverless macOS Apple Silicon Studio, Native Windows 10/11 WASAPI Engine, R8-Hardened Android 15 App & Safari MV3 WebAudio Extension**

[![macOS Silicon](https://img.shields.io/badge/macOS%2014.2%2B-CoreAudio%20Process%20Tap%20vDSP-7C4DFF?style=flat-square&logo=apple&logoColor=white)](releases/Equiliser-Pro-v1.0.0-macOS.dmg)
[![Windows 10/11](https://img.shields.io/badge/Windows%2010%2F11-WASAPI%2064--Bit%20DSP%20%2B%20Tray-0078D4?style=flat-square&logo=windows&logoColor=white)](windows/package.json)
[![Android Target](https://img.shields.io/badge/Android-API%2035%20%7C%20minSdk%2028-00E676?style=flat-square&logo=android&logoColor=white)](releases/Equiliser-Pro-v1.0.0-Android-Signed.apk)
[![Safari MV3](https://img.shields.io/badge/Safari-MV3%20WebAudio%20DSP-00E5FF?style=flat-square&logo=safari&logoColor=white)](releases/Equiliser-Pro-v1.0.0-Safari-Extension.zip)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline%20%7C%20Zero%20Mic-00E676?style=flat-square)](PRIVACY_POLICY.md)

</div>

---

## 4-Platform Feature Parity

| Capability | macOS (`macos/`) | Windows (`windows/`) | Android (`app/`) | Safari (`safari/`) |
|---|---|---|---|---|
| **Driverless / Native System DSP** | CoreAudio Process Tap (`vDSP` 64-bit, zero virtual driver) | Native WASAPI C++ Addon (`IAudioClient`, MMCSS Pro Audio) | Android 9+ `DynamicsProcessing` + `AudioFX` fallback | MV3 WebAudio `BiquadFilter` + `WaveShaper` + `DynamicsCompressor` |
| **10-Band EQ + 18 Presets** | Yes (Synced) | Yes (Synced) | Yes (Synced) | Yes (Synced) |
| **Smart Auto Preset (8-Genre Prototype Classifier)** | Yes (`<105 Hz` 2-pole LP + octave FFT, ~2s dwell) | Yes (`<105 Hz` 2-pole LP + octave FFT, ~2s dwell) | Yes (`SmartAutoPresetClassifier`, ~2s dwell) | Yes (`extractPreEqFeaturesFromPcm`, ~2s dwell) |
| **AutoEQ Headphone Calibration** | Series `AutoEqDatabase` | Series `AutoEqDatabase` | Series `AutoEqDatabase` | Series `AutoEqDatabase` |
| **Boom 3D Pro DSP Suite** | 3D Binaural, 8D Orbit, Sub-Bass, Exciter, Night Mode, `-0.1 dBFS` Limiter | 3D Binaural, 8D Orbit, Sub-Bass, Exciter, Night Mode, `-0.1 dBFS` Limiter | 3D Surround, Sub-Bass, Exciter, Night Mode, `-0.1 dBFS` Limiter | 3D M/S Binaural, 8D Orbit, Sub-Bass, Exciter, Night Mode, Limiter |
| **Per-App / Per-Tab Control** | Per-App Volume (0–200%), Mute & Output Routing | Per-App WASAPI Volume/Mute | Media & Call Clarity DSP | Per-Site/Tab WebAudio Pinning |
| **Visualizer & Edge Glow** | 8 Modes + 4-Sided Bezel Overlay + 6 Themes | 8 Modes + Multi-Monitor Edge Glow + 6 Themes | 8 Modes + 4-Sided Edge Glow + 6 Themes | Live Spectrum + Reactive Edge Glow + 6 Themes |
| **First-Launch `? Quick Guide`** | Tabbed Walkthrough + 1-Click Privacy Jump | Tabbed Walkthrough + Privacy & WASAPI | Interactive Quick Guide + Privacy Shield | Popup & Studio Quick Guide + 3-Step Enable |
| **Power & Idle Optimization** | 15s Auto-Idle Sleep + Occlusion Pause + Silent Fast Bypass | Visibility Pause + Native Silent Fast Bypass | `onPause`/`onResume` Throttling + Silent Skip | `document.hidden` rAF Pause + Adaptive Polling |

---

## Direct Download & Installation (`releases/`)

### 1. macOS (Apple Silicon, macOS 14.2+)
- **Download:** [`releases/Equiliser-Pro-v1.0.0-macOS.dmg`](releases/Equiliser-Pro-v1.0.0-macOS.dmg)
- **Install:** Open the `.dmg` and drag **Equiliser DSP.app** into **Applications** (or run `./macos/scripts/install_m4_mac.sh` from source).
- **First Launch:** Click **Start Driverless System DSP** and click **Allow** when macOS prompts for **System Audio Recording Only**.

### 2. Android (Android 9+, API 28–35)
- **Download:** [`releases/Equiliser-Pro-v1.0.0-Android-Signed.apk`](releases/Equiliser-Pro-v1.0.0-Android-Signed.apk) (R8-obfuscated, signed Release APK)
- **Install:** Open the APK on your Android device and allow installation from your browser/file manager.

### 3. Safari (macOS Safari MV3 Extension + Web Studio)
- **Download:** [`releases/Equiliser-Pro-v1.0.0-Safari-Extension.zip`](releases/Equiliser-Pro-v1.0.0-Safari-Extension.zip)
- **Enable in 3 Steps:**
  1. Unzip `Equiliser-Pro-v1.0.0-Safari-Extension.zip`.
  2. In Safari, open **Settings → Advanced** and enable **Show features for web developers**, then under **Develop** allow unsigned extensions (or convert `extension/` via `xcrun safari-web-extension-converter`).
  3. Enable **Equiliser Pro** in **Safari → Settings → Extensions**, or open `studio/index.html` directly in Safari.

### 4. Windows 10 & Windows 11 (x64 / arm64)
- **Production Bundle Verified:** `windows/dist/app.asar` (obfuscated JS + tests passing).
- **Build Installer on Windows:** Building the signed/NSIS `.exe` installer and Win32 native `wasapi_dsp.node` binary must be executed on Windows:
  ```bash
  cd windows
  npm install
  npm test
  npm run build:prod
  npx electron-builder --win nsis portable
  # Outputs in windows/dist/: Equiliser-Setup-1.0.0.exe and Equiliser.exe
  ```

---

## Privacy & macOS Status Bar Indicator Dot FAQ

- **Does Equiliser record my microphone or save audio?**
  **Never.** Equiliser Pro declares **zero microphone permission** on macOS (`NSMicrophoneUsageDescription` is omitted), **zero `INTERNET` permission** on Android, writes zero audio files to disk, and sends zero telemetry to any server. All DSP runs 100% locally in real-time RAM.
- **Why does a small indicator dot appear next to the macOS clock / Control Center?**
  macOS automatically displays a system status badge whenever an app uses **CoreAudio Process Tap** (`System Audio Recording Only`) to enhance system audio without third-party virtual drivers. It is **not** microphone recording. When audio stops for **15 seconds**, our **Smart Auto-Idle Sleep** detaches the tap so the indicator dot disappears automatically (`0.0%` CPU).

Read the full disclosure in [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

---

## Feature Showcase

| Android Call Clarity & Preview | 5 Core + 3 Studio Visualizers | Edge Glow Customizer | macOS Menu Bar Popover |
|---|---|---|---|
| ![Android](docs/assets/preview-android-eq-call.png) | ![Visualizers](docs/assets/preview-visualizer-modes.png) | ![Edge Glow](docs/assets/preview-edge-customizer.png) | ![macOS](docs/assets/preview-macos-menubar.png) |

---

## Developer Verification Commands
```bash
# macOS release bundle + .dmg
./macos/scripts/build_dmg.sh
python3 macos/scripts/verify_macos_sources.py

# Android R8 Release APK
./gradlew :app:test :app:assembleRelease --no-daemon

# Windows DSP tests & production bundle
cd windows && npm test && npm run build:prod

# Safari DSP tests & minified extension + zip
cd safari && node --test tests/dsp_engine.test.mjs && node scripts/build_safari.mjs
```
