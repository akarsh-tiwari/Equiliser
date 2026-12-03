<div align="center">

![Equiliser Pro Banner](docs/assets/hero-banner.png)

<img src="docs/assets/app-icon.png" alt="Equiliser Pro Icon" width="84" />

# Equiliser Pro v1.0.0 — Cross-Platform Audiophile DSP Suite

**Google Play–Ready Android 15 (API 35) System-Wide Parametric EQ, Apple Silicon M4 Native Menu Bar Companion & Windows 10/11 WASAPI Desktop Studio**

[![Android Target](https://img.shields.io/badge/Android-API%2035%20%7C%20minSdk%2028-00E676?style=flat-square&logo=android&logoColor=white)](app/build.gradle.kts)
[![Security](https://img.shields.io/badge/Security-R8%20Full%20Mode%20%2B%20AES--256--GCM-00E5FF?style=flat-square)](PRIVACY_POLICY.md)
[![macOS Silicon](https://img.shields.io/badge/macOS%2014%2B-Apple%20Silicon%20M4%20Menu%20Bar-7C4DFF?style=flat-square&logo=apple&logoColor=white)](EquiliserMac/Package.swift)
[![Windows 10/11](https://img.shields.io/badge/Windows%2010%2F11-WASAPI%2064--Bit%20DSP%20%2B%20Tray-0078D4?style=flat-square&logo=windows&logoColor=white)](windows/package.json)
[![Privacy](https://img.shields.io/badge/Network%20Access-Zero%20INTERNET%20Permission-00E676?style=flat-square)](PRIVACY_POLICY.md)

</div>

---

## Feature Showcase

### 1. Android Production App — Call Clarity DSP, 2.5s Audio Preview & Play Hardening
![Android Call Clarity and Preview](docs/assets/preview-android-eq-call.png)

### 2. 5 Selectable Real-Time FFT Visualizer Designs (+ 3 Studio Extras)
![5 Visualizer Modes](docs/assets/preview-visualizer-modes.png)

### 3. Full 4-Sided Reactive Edge-Lighting Customizer Sheet
![Edge Glow Customizer](docs/assets/preview-edge-customizer.png)

### 4. Apple Silicon M4 Menu Bar Companion App (`EquiliserMac`)
![macOS M4 Menu Bar Popover](docs/assets/preview-macos-menubar.png)

---

## What's New in Equiliser Pro v1.0.0

### Part 1: Google Play–Ready Android Application (`app/`, `targetSdk 35`, `minSdk 28`)
- **Smart Auto Preset Mode (`SmartAutoPresetClassifier`):** Optional **✨ Auto (By Song)** toggle across Android, macOS, Windows, and Safari that analyzes live sub-bass, mid-bass, vocal midrange, presence, and treble air in real time (with EMA smoothing and 4.5s anti-flicker hysteresis) to automatically select the ideal preset (e.g., *Bollywood & Hindi Vocals*, *Pure Sub-Bass Cannon 808s*, *Punchy Club & EDM*, *Acoustic & Ghazal*, *Podcast & Clear Speech*, *Rock & Metal*, *Lo-Fi Chill*, or *Harman Reference*).
- **Calling & Voice Communication DSP (`DspEngineManager`):** Monitors both `USAGE_MEDIA` and active cellular/VoIP calls (`AudioManager.MODE_IN_COMMUNICATION`, `MODE_IN_CALL`, `USAGE_VOICE_COMMUNICATION`). Enabling **Call Clarity & Voice Boost Mode** automatically activates a low-latency Call Clarity preset (cuts wind/rumble `<150 Hz`, boosts `1–4 kHz` speech intelligibility with gentle voice MBC + anti-feedback limiter) and cleanly restores your previous music preset the instant the call ends.
- **Zero-Blank Branded Splash Screen:** Built with `androidx.core:core-splashscreen` (`Theme.Equiliser.Splash`) on a pure `#000000` AMOLED backdrop with smooth fade + scale transition into Compose UI.
- **Tactile Pop SFX & 2.5s Studio Preset Audio Preview (`UiSoundAndPreviewController`):** Ultra-low-latency `SoundPool` tap feedback (`ui_pop.ogg`) with header mute toggle, paired with an offline 2.5s studio audio loop (`preset_preview_sample.ogg`) routed through active `DynamicsProcessing` so every preset change can be auditioned immediately.
- **5 Core Visualizer Engines & Full Edge-Glow Customizer (`EdgeGlowCustomizerSheet`):** Switch effortlessly between **Dynamic Frequency Bars**, **Circular Radial Pulse**, **Layered Fluid Waveform**, **Mirror Symmetrical Spectrum**, and **LED Studio VU Matrix** (plus Sub-Bass Earthquake, Starburst, and Minimal Vocal Line). Customize 4-sided edge glow with 2/3-stop smooth gradients, Bass-vs-Vocal color splits, `1.0–8.0 dp` thickness, corner radius matching (`Auto / 4–48 dp`), `0–28 dp` blur spread, opacity, and beat pulse sensitivity.
- **R8 Full Mode Obfuscation, KeyStore Encryption & Offline Privacy:**
  - `android.enableR8.fullMode=true`, `-repackageclasses 'o'`, `-optimizationpasses 5`, and debug log stripping (`Log.v/d/i`).
  - `EncryptedPreferenceVault` secures persisted EQ curves and custom presets with hardware-backed **AndroidKeyStore AES-256-GCM**.
  - `RuntimeIntegrityGuard` verifies release SHA-256 signing certificate integrity and flags debugging/hooking frameworks (`Frida` / `Xposed` / `Substrate`).
  - **Zero `INTERNET` permission**, prominent in-app permission rationale dialogs (`RecordAudioRationaleDialog` & `OverlayPermissionRationaleDialog`), and a dedicated built-in **Privacy & Security Shield** sheet ([PRIVACY_POLICY.md](PRIVACY_POLICY.md)).

### Part 2: Ultra-Lightweight Native macOS M4 Menu Bar App (`EquiliserMac/`)
- **Pure Menu Bar Accessory (`LSUIElement = true`):** Lives quietly in the macOS top Menu Bar with zero Dock clutter (`EquiliserMenuBar`).
- **Hardware-Accelerated Audio Graph (`M4AudioDspEngine`):** Combines `AVAudioUnitEQ` (10 ISO parametric bands + auto-preamp headroom) with Apple's native `kAudioUnitSubType_DynamicsProcessor` (`-0.1 dBFS` peak ceiling + Call Clarity voice leveling).
- **Zero-Idle CPU/GPU Enforcement:** Installs its lightweight `vDSP` spectrum tap on `mainMixerNode` only while the Menu Bar popover is visible, calling `removeTap(onBus: 0)` immediately upon closing.
- **Native Login & Cross-Platform Sync:** Uses `SMAppService.mainApp` for Launch at Login and shares all **18** built-in presets (including **MacBook Air M4 4-Speaker Studio** and **Call Clarity & Voice Boost**) + JSON preset import/export across Android, macOS, and Safari.

### Part 3: Full macOS Studio App & Safari Extension (`macos/`, `safari/`)
- **18 Synced Built-In Presets:** Identical RBJ biquad parameters across Android Kotlin, `EquiliserMac`, `macos/`, `windows/`, and `safari/`.
- **6 Adaptive Background Themes:** Pure AMOLED Black (`#000000`), Frosted Glass, Midnight Cyberpunk, Warm Studio Amber, Clean Light Silver, and Custom Gradient/Solid Picker.

### Part 4: Windows 10 & Windows 11 Desktop App (`windows/`)
- **Native WASAPI Loopback & 64-Bit DSP (`windows/native/wasapi_dsp.cc`):** Hooks into Windows system audio output via `IAudioClient` (`AUDCLNT_STREAMFLAGS_LOOPBACK`) on an MMCSS `"Pro Audio"` thread, with 64-bit RBJ biquad filtering, Equalizer APO live filter sync (`equiliser_live.txt`), AutoEQ `.txt` import, GraphicEQ export, and 2.5s Web Audio live preset preview.
- **System Tray & Power Efficiency:** Runs quietly from the Windows System Tray (Toggle Equalizer, Switch Presets, Open Full UI, Launch at Windows Startup, Quit) and automatically pauses visualizers and edge-lighting overlays on audio silence or when minimized to the tray.
- **Frameless AMOLED UI & Multi-Monitor Edge Lighting:** Custom frameless title bar, 6 background themes, 8 selectable visualizers, button pop SFX (`ui_pop.ogg`), branded splash logo, and per-display click-through reactive screen-edge lighting via `screen.getAllDisplays()`.
- **Automated Cloud Builds:** GitHub Actions ([build-windows.yml](.github/workflows/build-windows.yml)) compiles the native WASAPI addon and packages standalone `Equiliser.exe`, NSIS (`Equiliser-Setup-1.0.0.exe`), and MSI (`Equiliser-1.0.0.msi`) on `windows-latest`.

---

## Build & Verification Instructions

### Android Signed APK & Play Store AAB
Configure `release-keystore.jks` locally (or via environment properties `RELEASE_STORE_PASSWORD`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD`), then run:

```bash
# Produces custom-named builds (never app-debug.apk):
# - app/build/outputs/apk/debug/Equiliser-Pro-v1.0.0-debug.apk
# - app/build/outputs/apk/release/Equiliser-Pro-v1.0.0-release.apk
# - app/build/outputs/apk/release/Equiliser-Pro-v1.0.0-signed.apk
# - app/build/outputs/bundle/release/Equiliser-Pro-v1.0.0-release.aab
./gradlew clean assembleDebug assembleRelease bundleRelease --no-daemon
```

### macOS Apple Silicon M4 Menu Bar App & `.dmg`
On Apple Silicon macOS 14+:
```bash
./EquiliserMac/build_mac.sh
# Outputs:
# - EquiliserMac/build/Equiliser Pro.app
# - EquiliserMac/build/Equiliser-Pro-v1.0.0-macOS-M4.dmg
```

### Windows 10 & Windows 11 Installation Guide (For Users)

#### Option 1: Install via Installer or Portable `.exe` (Recommended)
1. Download the latest Windows build from **GitHub Releases** (or the `Equiliser-Windows-x64` artifact in **GitHub Actions**):
   - **Installer (Recommended):** `Equiliser-Setup-1.0.0.exe` (NSIS) or `Equiliser-1.0.0.msi`
   - **Portable (No Install):** `Equiliser.exe`
2. Double-click `Equiliser-Setup-1.0.0.exe` (if Windows SmartScreen shows a warning for an unsigned build, click **More info → Run anyway**).
3. Follow the installer wizard (it creates Desktop & Start Menu shortcuts automatically).
4. Launch **Equiliser Pro**:
   - **System Tray:** Closing the window (`✕`) minimizes Equiliser to the Windows notification area (System Tray). Right-click the tray icon to toggle DSP, switch presets, enable **Launch at Windows Startup**, or **Quit**.
   - **Power Efficiency:** Visualizers and multi-monitor edge lighting automatically pause when audio stops or when minimized to the tray.

#### Option 2: Enable System-Wide Parametric EQ Across All Windows Apps (Optional)
- Real-time WASAPI Loopback visualizers, multi-monitor edge lighting, and 2.5s preset preview work immediately out of the box.
- To apply the 10-band parametric EQ & Bass Boost **system-wide** across browsers, Spotify, games, and calls:
  1. Install [Equalizer APO](https://sourceforge.net/projects/equalizerapo/) on Windows and select your playback device(s) in its Configurator (reboot if prompted).
  2. Open `C:\Program Files\EqualizerAPO\config\config.txt` and add:
     ```txt
     Include: equiliser_live.txt
     ```
  3. Equiliser Pro automatically updates `equiliser_live.txt` in real time whenever you change bands, preamp, bass boost, or presets.

#### Option 3: Build from Source on Windows 10 / 11 (For Developers)
**Prerequisites:** [Node.js 22+](https://nodejs.org/), Python 3, and **Visual Studio Build Tools** (with *"Desktop development with C++"* workload).
```bash
git clone https://github.com/akarsh-tiwari/Equiliser.git
cd Equiliser/windows
npm install
npm test
npx node-gyp rebuild
npx electron-builder --win portable nsis msi
# Outputs in windows/dist/:
# - Equiliser.exe (Standalone portable executable)
# - Equiliser-Setup-1.0.0.exe (NSIS Installer)
# - Equiliser-1.0.0.msi (Windows MSI Installer)
```

### Cross-Platform Parity & Safari Tests
```bash
bash -n EquiliserMac/build_mac.sh
node --test windows/tests/windows_dsp.test.mjs
node --test safari/tests/dsp_engine.test.mjs
python3 macos/scripts/verify_macos_sources.py
```

---

<details>
<summary>Full 10-Screen Platform Gallery (macOS Studio, Safari & Android)</summary>

| # | Preview | Feature Spotlight |
|---|---|---|
| 01 | ![01](docs/screenshots/01.png) | macOS Main Equalizer UI (AMOLED Black Theme) |
| 02 | ![02](docs/screenshots/02.png) | macOS Menu Bar Popover Controller |
| 03 | ![03](docs/screenshots/03.png) | macOS Background Themes & Frosted Glass |
| 04 | ![04](docs/screenshots/04.png) | macOS Live Visualizer & Frequency Curve |
| 05 | ![05](docs/screenshots/05.png) | macOS Settings & Launch at Login |
| 06 | ![06](docs/screenshots/06.png) | Safari Extension Popup & Web Audio EQ |
| 07 | ![07](docs/screenshots/07.png) | Android Main EQ & Pro Presets |
| 08 | ![08](docs/screenshots/08.png) | Android Themes & Multi-Style Visualizer |
| 09 | ![09](docs/screenshots/09.png) | Android 4-Sided Reactive Screen-Edge Lighting |
| 10 | ![10](docs/screenshots/10.png) | Android Silent Background & Ultra-Low Battery Mode |

</details>

---

## Privacy & License

Equiliser Pro requests zero network permissions and performs 100% of DSP, FFT visualization, and preset encryption offline on your device. Read [PRIVACY_POLICY.md](PRIVACY_POLICY.md) for Google Play Data Safety details.
