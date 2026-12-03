# Equiliser Pro — Privacy Policy & Google Play Data Safety Disclosure

**Effective Date:** December 3, 2026  
**Package Name:** `com.equiliser.dsp`  
**Contact:** See the official repository [akarsh-tiwari/Equiliser](https://github.com/akarsh-tiwari/Equiliser)

---

## 1. Zero Data Collection & Zero Network Access

Equiliser Pro is engineered from the ground up as an **offline-first, privacy-respecting audio DSP engine**:

- **No `INTERNET` Permission:** The Android manifest (`AndroidManifest.xml`) intentionally excludes `android.permission.INTERNET` and `ACCESS_NETWORK_STATE`. Equiliser Pro is physically incapable of transmitting user data, audio buffers, analytics, crash logs, or telemetry to any remote server.
- **Zero Third-Party Trackers or Ad SDKs:** No advertising libraries, analytics trackers, or external cloud SDKs are bundled in the application.

## 2. How Permissions Are Used Locally On-Device

Every Android permission declared in `AndroidManifest.xml` exists strictly to drive local real-time audio processing and optional visualizers:

| Permission | Purpose | Stored / Shared Off-Device? |
|---|---|---|
| `MODIFY_AUDIO_SETTINGS` | Attaches Android's hardware `DynamicsProcessing`, `Equalizer`, and `LoudnessEnhancer` DSP stages to media & call sessions. | **No** |
| `RECORD_AUDIO` | Used **only** when you opt into the real-time visualizer or reactive edge glow to read transient FFT frequency magnitudes via `android.media.audiofx.Visualizer`. Zero microphone recording or audio file writing occurs. | **No** |
| `SYSTEM_ALERT_WINDOW` | Optional permission to render non-touch-blocking 4-sided reactive edge lighting above music apps during active playback (detaches automatically on pause). | **No** |
| `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Keeps active DSP filters alive during background media or VoIP playback when configured by the user. | **No** |
| `BLUETOOTH_CONNECT` | Reads the connected audio device name (e.g., headphone model) locally to auto-switch EQ profiles per device. | **No** |
| `RECEIVE_BOOT_COMPLETED` / `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Optional user controls to keep background DSP alive across reboots or Doze sleep. | **No** |

## 3. Call Clarity & Voice Communication Processing

When you explicitly enable **Call Clarity & Voice Boost Mode**, Equiliser Pro listens solely for system `AudioManager` communication mode transitions (`MODE_IN_COMMUNICATION` / `MODE_IN_CALL`) and applies real-time hardware `DynamicsProcessing` / `AudioEffect` EQ curves locally in memory. **Equiliser Pro never records, intercepts, stores, or transmits phone or VoIP call audio.**

## 4. Encrypted Local Storage (`AndroidKeyStore` AES-256-GCM)

All custom EQ presets, per-device profile mappings, and user preferences are stored locally in Android Jetpack DataStore encrypted with **AES-256-GCM** using a hardware-backed secret key stored inside the device's `AndroidKeyStore`.

---

## 5. Google Play Data Safety Form Summary

- **Does your app collect or share any required user data types?** **No**
- **Is all data encrypted in transit?** Not applicable (zero network access; no data leaves the device)
- **Can users request data deletion?** Users can clear app data or delete individual custom presets in-app at any time.
