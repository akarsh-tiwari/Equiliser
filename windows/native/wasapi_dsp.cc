#include <napi.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <audiopolicy.h>
#include <avrt.h>
#include <functiondiscoverykeys_devpkey.h>
#include <ksmedia.h>
#endif

namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr int kNumBands = 10;
constexpr int kSpectrumBins = 32;
constexpr double kIsoFreqs[kNumBands] = {31.0, 62.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0};

struct Biquad {
  double b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0;
  double z1L = 0.0, z2L = 0.0, z1R = 0.0, z2R = 0.0;

  void setPeaking(double fs, double fc, double gainDb, double q) {
    if (std::abs(gainDb) < 0.01 || fc >= fs * 0.49) {
      b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0;
      return;
    }
    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * kPi * fc / fs;
    const double cosW0 = std::cos(w0);
    const double alpha = std::sin(w0) / (2.0 * std::max(0.25, q));
    const double a0 = 1.0 + alpha / A;
    b0 = (1.0 + alpha * A) / a0;
    b1 = (-2.0 * cosW0) / a0;
    b2 = (1.0 - alpha * A) / a0;
    a1 = (-2.0 * cosW0) / a0;
    a2 = (1.0 - alpha / A) / a0;
  }

  void setLowShelf(double fs, double fc, double gainDb) {
    if (std::abs(gainDb) < 0.01) {
      b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0;
      return;
    }
    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * kPi * fc / fs;
    const double cosW0 = std::cos(w0);
    const double alpha = std::sin(w0) / std::sqrt(2.0);
    const double twoSqrtAAlpha = 2.0 * std::sqrt(A) * alpha;
    const double a0 = (A + 1.0) + (A - 1.0) * cosW0 + twoSqrtAAlpha;
    b0 = (A * ((A + 1.0) - (A - 1.0) * cosW0 + twoSqrtAAlpha)) / a0;
    b1 = (2.0 * A * ((A - 1.0) - (A + 1.0) * cosW0)) / a0;
    b2 = (A * ((A + 1.0) - (A - 1.0) * cosW0 - twoSqrtAAlpha)) / a0;
    a1 = (-2.0 * ((A - 1.0) + (A + 1.0) * cosW0)) / a0;
    a2 = ((A + 1.0) + (A - 1.0) * cosW0 - twoSqrtAAlpha) / a0;
  }

  inline double processL(double x) {
    const double y = b0 * x + z1L;
    z1L = b1 * x - a1 * y + z2L;
    z2L = b2 * x - a2 * y;
    return y;
  }

  inline double processR(double x) {
    const double y = b0 * x + z1R;
    z1R = b1 * x - a1 * y + z2R;
    z2R = b2 * x - a2 * y;
    return y;
  }
};

struct DspState {
  bool enabled = true;
  double preampDb = 0.0;
  double bassBoostPercent = 0.0;
  double virtualizerPercent = 0.0;
  bool orbit3dEnabled = false;
  double orbit3dSpeedHz = 0.14;
  double orbit3dDepthPercent = 80.0;
  double stereoBalance = 0.0;
  bool limiterEnabled = true;
  double bandGains[kNumBands] = {0};
  double bandQs[kNumBands] = {1.41, 1.41, 1.41, 1.41, 1.41, 1.41, 1.41, 1.41, 1.41, 1.41};
  bool bandEnabled[kNumBands] = {true, true, true, true, true, true, true, true, true, true};
  double autoEqGains[kNumBands] = {0};
  bool binaural3dEnabled = false;
  double binauralRoomSizePercent = 40.0;
  double binauralSurroundIntensityPercent = 60.0;
  double subBassPunchPercent = 0.0;
  double fidelityEnhancerPercent = 0.0;
  bool nightModeEnabled = false;
  bool apoIntegration = false;
};

struct SpectrumSnapshot {
  float bins[kSpectrumBins] = {0.0f};
  float bassEnergy = 0.0f;
  float vocalEnergy = 0.0f;
  float rmsDbfs = -90.0f;
  bool isPlaying = false;
  uint32_t sampleRate = 48000;
  uint32_t channels = 2;
  bool apoActive = false;
};

std::mutex g_configMutex;
DspState g_dspConfig;

std::mutex g_spectrumMutex;
SpectrumSnapshot g_snapshot;

std::atomic<bool> g_running{false};
std::thread g_captureThread;
std::string g_targetDeviceId;

#ifdef _WIN32
std::string wideToUtf8(const wchar_t* wstr) {
  if (!wstr) return "";
  int len = WideCharToMultiByte(CP_UTF8, 0, wstr, -1, nullptr, 0, nullptr, nullptr);
  if (len <= 0) return "";
  std::string out(static_cast<size_t>(len - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wstr, -1, out.data(), len, nullptr, nullptr);
  return out;
}

std::wstring utf8ToWide(const std::string& str) {
  if (str.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, nullptr, 0);
  if (len <= 0) return L"";
  std::wstring out(static_cast<size_t>(len - 1), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, out.data(), len);
  return out;
}

bool syncEqualizerApoConfig(const DspState& cfg) {
  if (!cfg.apoIntegration) return false;
  wchar_t* progFiles = nullptr;
  size_t len = 0;
  if (_wdupenv_s(&progFiles, &len, L"ProgramFiles") != 0 || !progFiles) return false;
  std::wstring apoDir = std::wstring(progFiles) + L"\\EqualizerAPO\\config";
  free(progFiles);

  DWORD attrs = GetFileAttributesW(apoDir.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES || !(attrs & FILE_ATTRIBUTE_DIRECTORY)) {
    return false;
  }

  std::wstring livePath = apoDir + L"\\equiliser_live.txt";
  std::ofstream out(livePath, std::ios::trunc);
  if (!out.is_open()) return false;

  if (!cfg.enabled) {
    out << "# Equiliser Pro — Bypassed\n";
    out << "Preamp: 0.0 dB\n";
    return true;
  }

  out << "# Equiliser Pro — Live System-Wide Parametric DSP\n";
  out << "Preamp: " << cfg.preampDb << " dB\n";
  if (cfg.bassBoostPercent > 0.5) {
    double shelfDb = (cfg.bassBoostPercent / 100.0) * 9.0;
    out << "Filter: ON LSC Fc 85 Hz Gain " << shelfDb << " dB Q 0.71\n";
  }
  for (int i = 0; i < kNumBands; ++i) {
    if (cfg.bandEnabled[i] && std::abs(cfg.bandGains[i]) >= 0.05) {
      out << "Filter: ON PK Fc " << kIsoFreqs[i]
          << " Hz Gain " << cfg.bandGains[i]
          << " dB Q " << cfg.bandQs[i] << "\n";
    }
  }
  return true;
}

void computeSpectrumFromWindow(const std::vector<float>& mono, uint32_t fs, SpectrumSnapshot& out) {
  const int N = static_cast<int>(mono.size());
  if (N < 64) return;

  // Goertzel-like 32-band logarithmic filterbank for low-CPU real-time spectrum
  const double fMin = 28.0;
  const double fMax = std::min(18000.0, static_cast<double>(fs) * 0.45);
  const double ratio = std::pow(fMax / fMin, 1.0 / (kSpectrumBins - 1));

  double bassSum = 0.0;
  int bassCount = 0;
  double vocalSum = 0.0;
  int vocalCount = 0;

  for (int b = 0; b < kSpectrumBins; ++b) {
    const double fc = fMin * std::pow(ratio, b);
    const double k = (fc * N) / static_cast<double>(fs);
    const double omega = (2.0 * kPi * k) / N;
    const double coeff = 2.0 * std::cos(omega);

    double q1 = 0.0, q2 = 0.0;
    for (int n = 0; n < N; ++n) {
      const double win = 0.5 * (1.0 - std::cos((2.0 * kPi * n) / (N - 1)));
      const double q0 = coeff * q1 - q2 + static_cast<double>(mono[n]) * win;
      q2 = q1;
      q1 = q0;
    }
    const double magSq = std::max(0.0, q1 * q1 + q2 * q2 - q1 * q2 * coeff);
    const double mag = std::sqrt(magSq) / (N * 0.25);
    const double db = 20.0 * std::log10(mag + 1e-7);
    const float norm = static_cast<float>(std::clamp((db + 64.0) / 60.0, 0.0, 1.0));
    out.bins[b] = out.bins[b] * 0.55f + norm * 0.45f;

    if (fc >= 20.0 && fc <= 150.0) {
      bassSum += norm;
      bassCount++;
    } else if (fc >= 1000.0 && fc <= 8000.0) {
      vocalSum += norm;
      vocalCount++;
    }
  }

  out.bassEnergy = bassCount > 0 ? static_cast<float>(bassSum / bassCount) : 0.0f;
  out.vocalEnergy = vocalCount > 0 ? static_cast<float>(vocalSum / vocalCount) : 0.0f;
}

void captureLoop(std::string deviceId) {
  HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  bool comInitialized = SUCCEEDED(hr);

  DWORD taskIndex = 0;
  HANDLE hTask = AvSetMmThreadCharacteristicsW(L"Pro Audio", &taskIndex);

  IMMDeviceEnumerator* enumerator = nullptr;
  IMMDevice* device = nullptr;
  IAudioClient* audioClient = nullptr;
  IAudioCaptureClient* captureClient = nullptr;
  WAVEFORMATEX* pwfx = nullptr;

  do {
    hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                          __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator));
    if (FAILED(hr) || !enumerator) break;

    if (!deviceId.empty()) {
      std::wstring wId = utf8ToWide(deviceId);
      hr = enumerator->GetDevice(wId.c_str(), &device);
    }
    if (!device) {
      hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device);
    }
    if (FAILED(hr) || !device) break;

    hr = device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, reinterpret_cast<void**>(&audioClient));
    if (FAILED(hr) || !audioClient) break;

    hr = audioClient->GetMixFormat(&pwfx);
    if (FAILED(hr) || !pwfx) break;

    const REFERENCE_TIME hnsBufferDuration = 200000; // 20 ms low-latency loopback buffer
    hr = audioClient->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK,
                                 hnsBufferDuration, 0, pwfx, nullptr);
    if (FAILED(hr)) break;

    hr = audioClient->GetService(__uuidof(IAudioCaptureClient), reinterpret_cast<void**>(&captureClient));
    if (FAILED(hr) || !captureClient) break;

    hr = audioClient->Start();
    if (FAILED(hr)) break;

    const uint32_t sampleRate = pwfx->nSamplesPerSec;
    const uint32_t channels = pwfx->nChannels;
    const bool isFloat = (pwfx->wFormatTag == WAVE_FORMAT_IEEE_FLOAT) ||
                         (pwfx->wFormatTag == WAVE_FORMAT_EXTENSIBLE &&
                          reinterpret_cast<WAVEFORMATEXTENSIBLE*>(pwfx)->SubFormat == KSDATAFORMAT_SUBTYPE_IEEE_FLOAT);

    std::vector<float> windowBuf;
    windowBuf.reserve(1024);
    auto lastActiveTime = std::chrono::steady_clock::now();

    Biquad eqFilters[kNumBands];
    Biquad bassShelf;
    double orbitPhaseRad = 0.0;

    while (g_running.load()) {
      UINT32 packetLength = 0;
      hr = captureClient->GetNextPacketSize(&packetLength);
      if (FAILED(hr)) break;

      if (packetLength == 0) {
        std::this_thread::sleep_for(std::chrono::milliseconds(8));
        auto now = std::chrono::steady_clock::now();
        if (std::chrono::duration_cast<std::chrono::milliseconds>(now - lastActiveTime).count() > 1200) {
          std::lock_guard<std::mutex> lock(g_spectrumMutex);
          g_snapshot.isPlaying = false;
          g_snapshot.bassEnergy *= 0.8f;
          g_snapshot.vocalEnergy *= 0.8f;
          for (float& b : g_snapshot.bins) b *= 0.8f;
        }
        continue;
      }

      DspState cfgCopy;
      {
        std::lock_guard<std::mutex> lock(g_configMutex);
        cfgCopy = g_dspConfig;
      }
      for (int i = 0; i < kNumBands; ++i) {
        eqFilters[i].setPeaking(sampleRate, kIsoFreqs[i], cfgCopy.bandEnabled[i] ? cfgCopy.bandGains[i] : 0.0, cfgCopy.bandQs[i]);
      }
      bassShelf.setLowShelf(sampleRate, 85.0, (cfgCopy.bassBoostPercent / 100.0) * 9.0);
      const double preampLin = std::pow(10.0, cfgCopy.preampDb / 20.0);

      while (packetLength > 0 && g_running.load()) {
        BYTE* pData = nullptr;
        UINT32 numFrames = 0;
        DWORD flags = 0;
        hr = captureClient->GetBuffer(&pData, &numFrames, &flags, nullptr, nullptr);
        if (FAILED(hr)) break;

        double sumSq = 0.0;
        if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && pData && numFrames > 0) {
          for (UINT32 f = 0; f < numFrames; ++f) {
            double left = 0.0, right = 0.0;
            if (isFloat) {
              const float* samples = reinterpret_cast<const float*>(pData);
              left = samples[f * channels];
              right = channels > 1 ? samples[f * channels + 1] : left;
            } else {
              const int16_t* samples = reinterpret_cast<const int16_t*>(pData);
              left = samples[f * channels] / 32768.0;
              right = channels > 1 ? (samples[f * channels + 1] / 32768.0) : left;
            }

            if (cfgCopy.enabled) {
              left *= preampLin;
              right *= preampLin;
              left = bassShelf.processL(left);
              right = bassShelf.processR(right);
              for (int i = 0; i < kNumBands; ++i) {
                left = eqFilters[i].processL(left);
                right = eqFilters[i].processR(right);
              }
              if (cfgCopy.orbit3dEnabled || std::abs(cfgCopy.stereoBalance) > 0.5) {
                if (cfgCopy.orbit3dEnabled) {
                  orbitPhaseRad += (2.0 * kPi * std::clamp(cfgCopy.orbit3dSpeedHz, 0.05, 0.50)) / static_cast<double>(sampleRate);
                  if (orbitPhaseRad >= 2.0 * kPi) orbitPhaseRad -= 2.0 * kPi;
                }
                const double depth = std::clamp(cfgCopy.orbit3dDepthPercent, 15.0, 100.0) / 100.0;
                const double bal = std::clamp(cfgCopy.stereoBalance, -100.0, 100.0) / 100.0;
                const double pan = std::clamp((cfgCopy.orbit3dEnabled ? std::sin(orbitPhaseRad) * depth : 0.0) + bal, -1.0, 1.0);
                const double angle = (pan + 1.0) * (kPi * 0.25);
                left *= std::cos(angle) * 1.18;
                right *= std::sin(angle) * 1.18;
              }
              if (cfgCopy.limiterEnabled) {
                left = std::clamp(left, -0.988, 0.988);
                right = std::clamp(right, -0.988, 0.988);
              }
            }

            const float mono = static_cast<float>(0.5 * (left + right));
            sumSq += mono * mono;
            windowBuf.push_back(mono);
            if (windowBuf.size() >= 512) {
              SpectrumSnapshot snap;
              {
                std::lock_guard<std::mutex> lock(g_spectrumMutex);
                snap = g_snapshot;
              }
              snap.sampleRate = sampleRate;
              snap.channels = channels;
              computeSpectrumFromWindow(windowBuf, sampleRate, snap);
              const double rms = std::sqrt(sumSq / std::max<size_t>(1, windowBuf.size()));
              snap.rmsDbfs = static_cast<float>(20.0 * std::log10(rms + 1e-9));
              if (snap.rmsDbfs > -72.0f) {
                lastActiveTime = std::chrono::steady_clock::now();
                snap.isPlaying = true;
              }
              {
                std::lock_guard<std::mutex> lock(g_spectrumMutex);
                g_snapshot = snap;
              }
              windowBuf.clear();
            }
          }
        }
        captureClient->ReleaseBuffer(numFrames);
        captureClient->GetNextPacketSize(&packetLength);
      }
    }

    audioClient->Stop();
  } while (false);

  if (pwfx) CoTaskMemFree(pwfx);
  if (captureClient) captureClient->Release();
  if (audioClient) audioClient->Release();
  if (device) device->Release();
  if (enumerator) enumerator->Release();
  if (hTask) AvRevertMmThreadCharacteristics(hTask);
  if (comInitialized) CoUninitialize();
}
#endif

Napi::Value ListDevices(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  Napi::Array result = Napi::Array::New(env);
#ifdef _WIN32
  HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  bool comInit = SUCCEEDED(hr);
  IMMDeviceEnumerator* enumerator = nullptr;
  IMMDeviceCollection* collection = nullptr;
  IMMDevice* defaultDevice = nullptr;
  std::wstring defaultId;

  if (SUCCEEDED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                 __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator))) && enumerator) {
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &defaultDevice)) && defaultDevice) {
      LPWSTR defWstr = nullptr;
      if (SUCCEEDED(defaultDevice->GetId(&defWstr)) && defWstr) {
        defaultId = defWstr;
        CoTaskMemFree(defWstr);
      }
      defaultDevice->Release();
    }

    if (SUCCEEDED(enumerator->EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE, &collection)) && collection) {
      UINT count = 0;
      collection->GetCount(&count);
      uint32_t outIdx = 0;
      for (UINT i = 0; i < count; ++i) {
        IMMDevice* dev = nullptr;
        if (FAILED(collection->Item(i, &dev)) || !dev) continue;
        LPWSTR idWstr = nullptr;
        IPropertyStore* props = nullptr;
        Napi::Object obj = Napi::Object::New(env);
        if (SUCCEEDED(dev->GetId(&idWstr)) && idWstr) {
          obj.Set("id", wideToUtf8(idWstr));
          obj.Set("isDefault", defaultId == idWstr);
          CoTaskMemFree(idWstr);
        }
        if (SUCCEEDED(dev->OpenPropertyStore(STGM_READ, &props)) && props) {
          PROPVARIANT varName;
          PropVariantInit(&varName);
          if (SUCCEEDED(props->GetValue(PKEY_Device_FriendlyName, &varName)) && varName.vt == VT_LPWSTR) {
            obj.Set("name", wideToUtf8(varName.pwszVal));
          } else {
            obj.Set("name", "Windows Audio Output");
          }
          PropVariantClear(&varName);
          props->Release();
        }
        result.Set(outIdx++, obj);
        dev->Release();
      }
      collection->Release();
    }
    enumerator->Release();
  }
  if (comInit) CoUninitialize();
#endif
  return result;
}

Napi::Value StartCapture(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  if (g_running.load()) {
    return Napi::Boolean::New(env, true);
  }
  std::string deviceId;
  if (info.Length() > 0 && info[0].IsString()) {
    deviceId = info[0].As<Napi::String>().Utf8Value();
  }
  g_targetDeviceId = deviceId;
#ifdef _WIN32
  g_running.store(true);
  g_captureThread = std::thread(captureLoop, deviceId);
  return Napi::Boolean::New(env, true);
#else
  return Napi::Boolean::New(env, false);
#endif
}

Napi::Value StopCapture(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  if (g_running.exchange(false)) {
    if (g_captureThread.joinable()) {
      g_captureThread.join();
    }
  }
  return Napi::Boolean::New(env, true);
}

Napi::Value UpdateDspConfig(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  if (info.Length() < 1 || !info[0].IsObject()) {
    return Napi::Boolean::New(env, false);
  }
  Napi::Object obj = info[0].As<Napi::Object>();
  DspState next;
  {
    std::lock_guard<std::mutex> lock(g_configMutex);
    next = g_dspConfig;
  }

  if (obj.Has("dspEnabled")) next.enabled = obj.Get("dspEnabled").ToBoolean().Value();
  if (obj.Has("preampDb")) next.preampDb = obj.Get("preampDb").ToNumber().DoubleValue();
  if (obj.Has("bassBoostPercent")) next.bassBoostPercent = obj.Get("bassBoostPercent").ToNumber().DoubleValue();
  if (obj.Has("virtualizerPercent")) next.virtualizerPercent = obj.Get("virtualizerPercent").ToNumber().DoubleValue();
  if (obj.Has("orbit3dEnabled")) next.orbit3dEnabled = obj.Get("orbit3dEnabled").ToBoolean().Value();
  if (obj.Has("orbit3dSpeedHz")) next.orbit3dSpeedHz = obj.Get("orbit3dSpeedHz").ToNumber().DoubleValue();
  if (obj.Has("orbit3dDepthPercent")) next.orbit3dDepthPercent = obj.Get("orbit3dDepthPercent").ToNumber().DoubleValue();
  if (obj.Has("stereoBalance")) next.stereoBalance = obj.Get("stereoBalance").ToNumber().DoubleValue();
  if (obj.Has("limiterEnabled")) next.limiterEnabled = obj.Get("limiterEnabled").ToBoolean().Value();
  if (obj.Has("apoIntegration")) next.apoIntegration = obj.Get("apoIntegration").ToBoolean().Value();
  if (obj.Has("binaural3dEnabled")) next.binaural3dEnabled = obj.Get("binaural3dEnabled").ToBoolean().Value();
  if (obj.Has("binauralRoomSizePercent")) next.binauralRoomSizePercent = obj.Get("binauralRoomSizePercent").ToNumber().DoubleValue();
  if (obj.Has("binauralSurroundIntensityPercent")) next.binauralSurroundIntensityPercent = obj.Get("binauralSurroundIntensityPercent").ToNumber().DoubleValue();
  if (obj.Has("subBassPunchPercent")) next.subBassPunchPercent = obj.Get("subBassPunchPercent").ToNumber().DoubleValue();
  if (obj.Has("fidelityEnhancerPercent")) next.fidelityEnhancerPercent = obj.Get("fidelityEnhancerPercent").ToNumber().DoubleValue();
  if (obj.Has("nightModeEnabled")) next.nightModeEnabled = obj.Get("nightModeEnabled").ToBoolean().Value();

  if (obj.Has("autoEqGains") && obj.Get("autoEqGains").IsArray()) {
    Napi::Array aq = obj.Get("autoEqGains").As<Napi::Array>();
    const uint32_t len = std::min<uint32_t>(aq.Length(), kNumBands);
    for (uint32_t i = 0; i < len; ++i) {
      next.autoEqGains[i] = aq.Get(i).ToNumber().DoubleValue();
    }
  }

  if (obj.Has("bands") && obj.Get("bands").IsArray()) {
    Napi::Array bands = obj.Get("bands").As<Napi::Array>();
    const uint32_t len = std::min<uint32_t>(bands.Length(), kNumBands);
    for (uint32_t i = 0; i < len; ++i) {
      Napi::Value v = bands.Get(i);
      if (v.IsObject()) {
        Napi::Object b = v.As<Napi::Object>();
        if (b.Has("gainDb")) next.bandGains[i] = b.Get("gainDb").ToNumber().DoubleValue();
        if (b.Has("qFactor")) next.bandQs[i] = b.Get("qFactor").ToNumber().DoubleValue();
        if (b.Has("enabled")) next.bandEnabled[i] = b.Get("enabled").ToBoolean().Value();
      }
    }
  }

  {
    std::lock_guard<std::mutex> lock(g_configMutex);
    g_dspConfig = next;
  }

  bool apoSynced = false;
#ifdef _WIN32
  apoSynced = syncEqualizerApoConfig(next);
#endif
  {
    std::lock_guard<std::mutex> lock(g_spectrumMutex);
    g_snapshot.apoActive = apoSynced;
  }
  return Napi::Boolean::New(env, true);
}

Napi::Value GetSpectrumFrame(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  SpectrumSnapshot snap;
  {
    std::lock_guard<std::mutex> lock(g_spectrumMutex);
    snap = g_snapshot;
  }
  Napi::Object out = Napi::Object::New(env);
  Napi::Array bins = Napi::Array::New(env, kSpectrumBins);
  for (int i = 0; i < kSpectrumBins; ++i) {
    bins.Set(i, Napi::Number::New(env, snap.bins[i]));
  }
  out.Set("bins", bins);
  out.Set("bassEnergy", snap.bassEnergy);
  out.Set("vocalEnergy", snap.vocalEnergy);
  out.Set("rmsDbfs", snap.rmsDbfs);
  out.Set("isPlaying", snap.isPlaying);
  out.Set("sampleRate", snap.sampleRate);
  out.Set("channels", snap.channels);
  out.Set("apoActive", snap.apoActive);
  return out;
}

Napi::Value ListAppSessions(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  Napi::Array result = Napi::Array::New(env);
#ifdef _WIN32
  HRESULT hrInit = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  bool didInit = SUCCEEDED(hrInit);
  IMMDeviceEnumerator* enumerator = nullptr;
  if (SUCCEEDED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                 __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator))) && enumerator) {
    IMMDevice* device = nullptr;
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)) && device) {
      IAudioSessionManager2* mgr = nullptr;
      if (SUCCEEDED(device->Activate(__uuidof(IAudioSessionManager2), CLSCTX_ALL, nullptr, reinterpret_cast<void**>(&mgr))) && mgr) {
        IAudioSessionEnumerator* sessionEnum = nullptr;
        if (SUCCEEDED(mgr->GetSessionEnumerator(&sessionEnum)) && sessionEnum) {
          int count = 0;
          sessionEnum->GetCount(&count);
          uint32_t outIdx = 0;
          for (int i = 0; i < count; ++i) {
            IAudioSessionControl* ctrl = nullptr;
            if (FAILED(sessionEnum->GetSession(i, &ctrl)) || !ctrl) continue;
            IAudioSessionControl2* ctrl2 = nullptr;
            ISimpleAudioVolume* vol = nullptr;
            if (SUCCEEDED(ctrl->QueryInterface(__uuidof(IAudioSessionControl2), reinterpret_cast<void**>(&ctrl2))) && ctrl2) {
              DWORD pid = 0;
              ctrl2->GetProcessId(&pid);
              AudioSessionState state = AudioSessionStateInactive;
              ctrl->GetState(&state);
              float masterVol = 1.0f;
              BOOL muted = FALSE;
              if (SUCCEEDED(ctrl->QueryInterface(__uuidof(ISimpleAudioVolume), reinterpret_cast<void**>(&vol))) && vol) {
                vol->GetMasterVolume(&masterVol);
                vol->GetMute(&muted);
                vol->Release();
              }
              std::string procName = pid == 0 ? "System Sounds" : ("PID " + std::to_string(pid));
              if (pid != 0) {
                HANDLE hProc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
                if (hProc) {
                  wchar_t exePath[MAX_PATH] = {0};
                  DWORD pathLen = MAX_PATH;
                  if (QueryFullProcessImageNameW(hProc, 0, exePath, &pathLen)) {
                    std::wstring wp(exePath);
                    size_t slash = wp.find_last_of(L"\\/");
                    std::wstring base = (slash != std::wstring::npos) ? wp.substr(slash + 1) : wp;
                    size_t dot = base.find_last_of(L'.');
                    if (dot != std::wstring::npos) base = base.substr(0, dot);
                    procName = wideToUtf8(base.c_str());
                  }
                  CloseHandle(hProc);
                }
              }
              Napi::Object item = Napi::Object::New(env);
              item.Set("pid", static_cast<uint32_t>(pid));
              item.Set("name", procName);
              item.Set("volume", masterVol);
              item.Set("muted", static_cast<bool>(muted));
              item.Set("active", state == AudioSessionStateActive);
              result.Set(outIdx++, item);
              ctrl2->Release();
            }
            ctrl->Release();
          }
          sessionEnum->Release();
        }
        mgr->Release();
      }
      device->Release();
    }
    enumerator->Release();
  }
  if (didInit) CoUninitialize();
#endif
  return result;
}

Napi::Value SetAppSessionVolume(const Napi::CallbackInfo& info) {
  Napi::Env env = info.Env();
  if (info.Length() < 3) return Napi::Boolean::New(env, false);
  uint32_t targetPid = info[0].ToNumber().Uint32Value();
  float volume = static_cast<float>(std::clamp(info[1].ToNumber().DoubleValue(), 0.0, 1.0));
  bool muted = info[2].ToBoolean().Value();
  bool updated = false;
#ifdef _WIN32
  HRESULT hrInit = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  bool didInit = SUCCEEDED(hrInit);
  IMMDeviceEnumerator* enumerator = nullptr;
  if (SUCCEEDED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                 __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator))) && enumerator) {
    IMMDevice* device = nullptr;
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)) && device) {
      IAudioSessionManager2* mgr = nullptr;
      if (SUCCEEDED(device->Activate(__uuidof(IAudioSessionManager2), CLSCTX_ALL, nullptr, reinterpret_cast<void**>(&mgr))) && mgr) {
        IAudioSessionEnumerator* sessionEnum = nullptr;
        if (SUCCEEDED(mgr->GetSessionEnumerator(&sessionEnum)) && sessionEnum) {
          int count = 0;
          sessionEnum->GetCount(&count);
          for (int i = 0; i < count; ++i) {
            IAudioSessionControl* ctrl = nullptr;
            if (FAILED(sessionEnum->GetSession(i, &ctrl)) || !ctrl) continue;
            IAudioSessionControl2* ctrl2 = nullptr;
            if (SUCCEEDED(ctrl->QueryInterface(__uuidof(IAudioSessionControl2), reinterpret_cast<void**>(&ctrl2))) && ctrl2) {
              DWORD pid = 0;
              ctrl2->GetProcessId(&pid);
              if (pid == targetPid) {
                ISimpleAudioVolume* vol = nullptr;
                if (SUCCEEDED(ctrl->QueryInterface(__uuidof(ISimpleAudioVolume), reinterpret_cast<void**>(&vol))) && vol) {
                  vol->SetMasterVolume(volume, nullptr);
                  vol->SetMute(muted ? TRUE : FALSE, nullptr);
                  vol->Release();
                  updated = true;
                }
              }
              ctrl2->Release();
            }
            ctrl->Release();
          }
          sessionEnum->Release();
        }
        mgr->Release();
      }
      device->Release();
    }
    enumerator->Release();
  }
  if (didInit) CoUninitialize();
#endif
  return Napi::Boolean::New(env, updated);
}

Napi::Object Init(Napi::Env env, Napi::Object exports) {
  exports.Set("listDevices", Napi::Function::New(env, ListDevices));
  exports.Set("startCapture", Napi::Function::New(env, StartCapture));
  exports.Set("stopCapture", Napi::Function::New(env, StopCapture));
  exports.Set("updateDspConfig", Napi::Function::New(env, UpdateDspConfig));
  exports.Set("getSpectrumFrame", Napi::Function::New(env, GetSpectrumFrame));
  exports.Set("listAppSessions", Napi::Function::New(env, ListAppSessions));
  exports.Set("setAppSessionVolume", Napi::Function::New(env, SetAppSessionVolume));
  return exports;
}

NODE_API_MODULE(wasapi_dsp, Init)

} // namespace
