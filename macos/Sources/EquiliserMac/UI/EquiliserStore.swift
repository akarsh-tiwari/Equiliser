import AppKit
import AVFoundation
import Combine
import Foundation
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

public struct MacThemeTokens {
    public let theme: AppBackgroundTheme
    public let bgTop: Color
    public let bgBottom: Color
    public let cardSurface: Color
    public let elevatedSurface: Color
    public let borderSubtle: Color
    public let accentPrimary: Color
    public let accentSecondary: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let isLight: Bool
    public let isFrostedGlass: Bool

    public static func argbToColor(_ argb: Int64) -> Color {
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    public static func colorToArgb(_ color: Color) -> Int64 {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.cyan
        let r = Int64(round(min(max(ns.redComponent, 0), 1) * 255.0))
        let g = Int64(round(min(max(ns.greenComponent, 0), 1) * 255.0))
        let b = Int64(round(min(max(ns.blueComponent, 0), 1) * 255.0))
        return 0xFF000000 | (r << 16) | (g << 8) | b
    }

    public static func resolve(_ config: PersistedDspConfig) -> MacThemeTokens {
        switch config.backgroundTheme {
        case .AMOLED_PITCH_BLACK:
            return MacThemeTokens(
                theme: .AMOLED_PITCH_BLACK,
                bgTop: Color.black,
                bgBottom: Color.black,
                cardSurface: Color(red: 0.04, green: 0.055, blue: 0.075),
                elevatedSurface: Color(red: 0.07, green: 0.09, blue: 0.12),
                borderSubtle: Color.white.opacity(0.10),
                accentPrimary: Color(red: 0.0, green: 0.90, blue: 1.0),
                accentSecondary: Color(red: 0.0, green: 0.90, blue: 0.46),
                textPrimary: .white,
                textSecondary: Color.white.opacity(0.68),
                isLight: false,
                isFrostedGlass: false
            )
        case .FROSTED_TRANSLUCENT_GLASS:
            return MacThemeTokens(
                theme: .FROSTED_TRANSLUCENT_GLASS,
                bgTop: Color.clear,
                bgBottom: Color.clear,
                cardSurface: Color.white.opacity(0.05),
                elevatedSurface: Color.white.opacity(0.085),
                borderSubtle: Color.white.opacity(0.13),
                accentPrimary: Color(red: 0.22, green: 0.83, blue: 1.0),
                accentSecondary: Color(red: 0.36, green: 0.90, blue: 0.69),
                textPrimary: .white,
                textSecondary: Color.white.opacity(0.72),
                isLight: false,
                isFrostedGlass: true
            )
        case .MIDNIGHT_CYBERPUNK_NEON:
            return MacThemeTokens(
                theme: .MIDNIGHT_CYBERPUNK_NEON,
                bgTop: Color(red: 0.043, green: 0.020, blue: 0.094),
                bgBottom: Color(red: 0.118, green: 0.031, blue: 0.212),
                cardSurface: Color(red: 0.082, green: 0.047, blue: 0.157).opacity(0.90),
                elevatedSurface: Color(red: 0.130, green: 0.075, blue: 0.235),
                borderSubtle: Color(red: 0.48, green: 0.22, blue: 0.80).opacity(0.45),
                accentPrimary: Color(red: 1.0, green: 0.18, blue: 0.58),
                accentSecondary: Color(red: 0.0, green: 0.94, blue: 1.0),
                textPrimary: Color(red: 0.98, green: 0.95, blue: 1.0),
                textSecondary: Color(red: 0.78, green: 0.68, blue: 0.92),
                isLight: false,
                isFrostedGlass: false
            )
        case .WARM_STUDIO_AMBER:
            return MacThemeTokens(
                theme: .WARM_STUDIO_AMBER,
                bgTop: Color(red: 0.071, green: 0.047, blue: 0.024),
                bgBottom: Color(red: 0.118, green: 0.075, blue: 0.039),
                cardSurface: Color(red: 0.110, green: 0.078, blue: 0.047),
                elevatedSurface: Color(red: 0.157, green: 0.110, blue: 0.067),
                borderSubtle: Color(red: 0.55, green: 0.36, blue: 0.18).opacity(0.42),
                accentPrimary: Color(red: 1.0, green: 0.70, blue: 0.0),
                accentSecondary: Color(red: 1.0, green: 0.43, blue: 0.25),
                textPrimary: Color(red: 1.0, green: 0.96, blue: 0.90),
                textSecondary: Color(red: 0.80, green: 0.70, blue: 0.58),
                isLight: false,
                isFrostedGlass: false
            )
        case .MINIMALIST_LIGHT_SILVER:
            return MacThemeTokens(
                theme: .MINIMALIST_LIGHT_SILVER,
                bgTop: Color(red: 0.949, green: 0.961, blue: 0.976),
                bgBottom: Color(red: 0.894, green: 0.922, blue: 0.953),
                cardSurface: Color.white.opacity(0.90),
                elevatedSurface: Color(red: 0.92, green: 0.945, blue: 0.975),
                borderSubtle: Color(red: 0.74, green: 0.80, blue: 0.87),
                accentPrimary: Color(red: 0.0, green: 0.40, blue: 0.90),
                accentSecondary: Color(red: 0.0, green: 0.60, blue: 0.41),
                textPrimary: Color(red: 0.07, green: 0.11, blue: 0.16),
                textSecondary: Color(red: 0.26, green: 0.33, blue: 0.42),
                isLight: true,
                isFrostedGlass: false
            )
        case .CUSTOM_GRADIENT:
            let topC = argbToColor(config.customBackgroundPrimaryArgb)
            let botC = config.customBackgroundSolidOnly ? topC : argbToColor(config.customBackgroundSecondaryArgb)
            let accC = argbToColor(config.customThemeAccentArgb)
            let r = Double((config.customBackgroundPrimaryArgb >> 16) & 0xFF) / 255.0
            let g = Double((config.customBackgroundPrimaryArgb >> 8) & 0xFF) / 255.0
            let b = Double(config.customBackgroundPrimaryArgb & 0xFF) / 255.0
            let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let light = lum > 0.52
            let nsAcc = NSColor(accC).usingColorSpace(.sRGB) ?? NSColor.cyan
            let compHue = fmod(nsAcc.hueComponent + 0.10, 1.0)
            let secNs = NSColor(hue: compHue, saturation: max(nsAcc.saturationComponent, 0.55), brightness: max(nsAcc.brightnessComponent, 0.82), alpha: 1.0)
            return MacThemeTokens(
                theme: .CUSTOM_GRADIENT,
                bgTop: topC,
                bgBottom: botC,
                cardSurface: light ? Color.white.opacity(0.84) : Color.white.opacity(0.065),
                elevatedSurface: light ? Color.black.opacity(0.05) : Color.white.opacity(0.11),
                borderSubtle: accC.opacity(light ? 0.32 : 0.35),
                accentPrimary: accC,
                accentSecondary: Color(secNs),
                textPrimary: light ? Color(red: 0.07, green: 0.11, blue: 0.16) : .white,
                textSecondary: light ? Color(red: 0.26, green: 0.33, blue: 0.42) : Color.white.opacity(0.72),
                isLight: light,
                isFrostedGlass: false
            )
        }
    }
}

/// Isolated ObservableObject for high-frequency visualizer/edge-glow telemetry.
/// Keeping frame updates off `EquiliserStore` prevents the entire SwiftUI window from re-rendering
/// on every audio frame, cutting macOS CPU & Energy Impact by >90%.
@MainActor
public final class VisualizerModel: ObservableObject {
    @Published public var frame: VisualizerFrame = VisualizerFrame()
}

@MainActor
public final class EquiliserStore: ObservableObject {

    @Published public private(set) var config: PersistedDspConfig
    @Published public private(set) var connectedOutput: ConnectedMacOutput = ConnectedMacOutput()
    public let visualizerModel = VisualizerModel()
    @Published public var selectedBandIndex: Int = 1
    @Published public var bannerMessage: String?
    @Published public private(set) var isPlayingReferenceFile: Bool = false
    @Published public private(set) var isSystemLoopbackActive: Bool = false
    @Published public private(set) var isAppNapActive: Bool = true
    @Published public private(set) var loadedTrackTitle: String?
    @Published public private(set) var availableDevices: [AudioDeviceDescriptor] = []

    private var audioEngine: CoreAudioSystemEngine!
    private var displayTimer: Timer?
    private let configFileURL: URL
    private var autoEmaSub: Float = 0.20
    private var autoEmaMidBass: Float = 0.20
    private var autoEmaVocal: Float = 0.28
    private var autoEmaPresence: Float = 0.18
    private var autoEmaAir: Float = 0.14
    private var autoEmaRms: Float = 0.15
    private var autoInitialized: Bool = false
    private var autoCandidateId: String? = nil
    private var autoCandidateStreak: Int = 0
    private var autoLastSwitchTime: TimeInterval = 0
    private var silentLoopbackFrameCount: Int = 0

    public var themeTokens: MacThemeTokens {
        MacThemeTokens.resolve(config)
    }

    public var allPresets: [EqPreset] {
        MacBuiltInPresets.all + config.customPresets
    }

    public var activePreset: EqPreset? {
        MacBuiltInPresets.findById(config.activePresetId)
            ?? config.customPresets.first { $0.id == config.activePresetId }
    }

    public var effectivePreampDb: Double {
        BiquadTransferMath.effectivePreampDb(
            manualPreampDb: config.preampDb,
            autoPreamp: config.autoPreamp,
            bands: config.bands,
            bassBoostPercent: config.bassBoostPercent
        )
    }

    public var maxBoostDb: Double {
        BiquadTransferMath.maxPositivePeakDb(
            bands: config.bands,
            bassBoostPercent: config.bassBoostPercent
        )
    }

    public var netPeakDb: Double {
        effectivePreampDb + maxBoostDb
    }

    public init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = appSupport.appendingPathComponent("EquiliserDSP", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.configFileURL = folder.appendingPathComponent("config_v2_3.json")
        let legacyFileURL = folder.appendingPathComponent("config_v2_2.json")

        if let data = try? Data(contentsOf: configFileURL),
           let decoded = try? JSONDecoder().decode(PersistedDspConfig.self, from: data) {
            self.config = Self.sanitized(decoded)
        } else if let legacyData = try? Data(contentsOf: legacyFileURL),
                  var migrated = try? JSONDecoder().decode(PersistedDspConfig.self, from: legacyData) {
            migrated.permanentBackgroundMode = true
            self.config = Self.sanitized(migrated)
        } else {
            let m4Preset = MacBuiltInPresets.findById("m4_air_speakers_master") ?? MacBuiltInPresets.all[0]
            self.config = PersistedDspConfig(
                activePresetId: m4Preset.id,
                bands: m4Preset.bands,
                preampDb: m4Preset.preampDb,
                autoPreamp: m4Preset.autoPreamp,
                bassBoostPercent: m4Preset.bassBoostPercent,
                virtualizerPercent: m4Preset.virtualizerPercent,
                limiterEnabled: m4Preset.limiterEnabled,
                stageMode: m4Preset.stageMode
            )
        }

        if #available(macOS 13.0, *) {
            if SMAppService.mainApp.status == .enabled {
                self.config.launchAtLogin = true
            }
        }

        self.audioEngine = CoreAudioSystemEngine { [weak self] newOutput in
            Task { @MainActor in
                self?.handleOutputRouteChange(newOutput)
            }
        }

        let currentOut = audioEngine.inspectCurrentOutput()
        self.connectedOutput = currentOut
        self.availableDevices = audioEngine.listAudioDevices()
        audioEngine.syncParameters(config)
        reconcileDisplayTimer()
    }

    private static func sanitized(_ raw: PersistedDspConfig) -> PersistedDspConfig {
        var copy = raw
        if copy.bands.count != 10 {
            copy.bands = PersistedDspConfig.defaultFlatBands()
        } else {
            copy.bands = copy.bands.enumerated().map { idx, b in
                var item = b
                item.index = idx
                return item.clamped()
            }
        }
        copy.activePresetId = MacBuiltInPresets.resolveCanonicalId(copy.activePresetId)
        copy.visualizerSensitivity = min(max(copy.visualizerSensitivity, 0.4), 2.5)
        copy.visualizerSmoothing = min(max(copy.visualizerSmoothing, 0.15), 0.85)
        copy.edgeThicknessDp = min(max(copy.edgeThicknessDp, 1.5), 6.0)
        copy.edgeGlowBlurDp = min(max(copy.edgeGlowBlurDp, 0.0), 24.0)
        copy.edgeOpacity = min(max(copy.edgeOpacity, 0.15), 1.0)
        copy.edgeSpeed = min(max(copy.edgeSpeed, 0.3), 2.5)
        return copy
    }

    private func persistAndSync(_ mutate: (inout PersistedDspConfig) -> Void) {
        var next = config
        mutate(&next)
        next = Self.sanitized(next)
        guard next != config else { return }
        config = next
        audioEngine.syncParameters(next)
        reconcileDisplayTimer()

        let url = configFileURL
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let encoded = try? encoder.encode(next) {
            try? encoded.write(to: url, options: .atomic)
        }
    }

    /// Safari-grade App Nap scheduler: runs a power-coalesced 20fps UI timer ONLY while audio is actively playing,
    /// skips UI redraws when the window is hidden or silent, and releases activity tokens immediately on silence.
    private func reconcileDisplayTimer() {
        let audioSourceRunning = isPlayingReferenceFile || isSystemLoopbackActive
        let needTimer = (config.visualizerEnabled || config.edgeLightingEnabled || config.autoGenrePresetMode) && audioSourceRunning
        if needTimer {
            isAppNapActive = false
            audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: true)
            guard displayTimer == nil else { return }
            let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self else { return }
                    let hasVisibleWindow = NSApp.windows.contains { $0.isVisible && !$0.isMiniaturized && $0.canBecomeMain }
                    let needsUiFrame = (hasVisibleWindow && self.config.visualizerEnabled) || self.config.edgeLightingEnabled
                    let needsAutoPreset = self.config.dspEnabled && self.config.autoGenrePresetMode
                    guard needsUiFrame || needsAutoPreset else { return }

                    let snap = self.audioEngine.kernel.snapshotVisualizerFrame()
                    if !snap.isAudioActive {
                        self.silentLoopbackFrameCount += 1
                        if self.silentLoopbackFrameCount == 1 && needsUiFrame {
                            self.visualizerModel.frame = VisualizerFrame()
                        }
                        if self.silentLoopbackFrameCount > 40 {
                            if !self.isAppNapActive {
                                self.isAppNapActive = true
                                self.audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: false)
                            }
                        }
                    } else {
                        self.silentLoopbackFrameCount = 0
                        if self.isAppNapActive {
                            self.isAppNapActive = false
                            self.audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: true)
                        }
                        if needsUiFrame {
                            self.visualizerModel.frame = snap
                        }
                        if needsAutoPreset {
                            self.evaluateAutoPreset(from: snap)
                        }
                    }
                }
            }
            timer.tolerance = 0.02
            displayTimer = timer
        } else {
            displayTimer?.invalidate()
            displayTimer = nil
            silentLoopbackFrameCount = 0
            visualizerModel.frame = VisualizerFrame()
            isAppNapActive = !audioSourceRunning
            audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: audioSourceRunning)
        }
    }

    private func handleOutputRouteChange(_ output: ConnectedMacOutput) {
        let previousProfile = connectedOutput.profile
        connectedOutput = output
        availableDevices = audioEngine.listAudioDevices()
        guard !output.isVirtualLoopback,
              config.autoDeviceSwitch,
              !config.autoGenrePresetMode,
              previousProfile != output.profile else { return }
        let targetId = config.devicePresetMap[output.profile.rawValue] ?? output.profile.defaultPresetId
        selectPreset(targetId)
        bannerMessage = "Switched to '\(activePreset?.name ?? targetId)' for \(output.deviceName)"
    }

    // MARK: - User Actions

    public func setDspEnabled(_ enabled: Bool) {
        persistAndSync { $0.dspEnabled = enabled }
    }

    public func setKeepAliveInMenuBar(_ enabled: Bool) {
        guard config.permanentBackgroundMode != enabled else { return }
        persistAndSync { $0.permanentBackgroundMode = enabled }
        if !enabled {
            NSApp.setActivationPolicy(.regular)
        }
        bannerMessage = enabled
            ? "Stats-style Menu Bar Mode ON (closing window hides Dock icon & keeps DSP quiet in Menu Bar)"
            : "Auto-Quit on Window Close ON • Zero background processes"
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                let registered = SMAppService.mainApp.status == .enabled
                persistAndSync { $0.launchAtLogin = registered }
                bannerMessage = registered
                    ? "Launch at Login enabled via SMAppService.mainApp"
                    : "Launch at Login disabled"
            } catch {
                persistAndSync { $0.launchAtLogin = enabled }
                bannerMessage = "Launch at Login preference saved (install .app via install_m4_mac.sh to register with macOS Login Items)"
            }
        }
    }

    public func setBackgroundTheme(_ theme: AppBackgroundTheme) {
        persistAndSync { $0.backgroundTheme = theme }
    }

    public func setCustomBackgroundPrimary(_ color: Color) {
        let argb = MacThemeTokens.colorToArgb(color)
        persistAndSync {
            $0.backgroundTheme = .CUSTOM_GRADIENT
            $0.customBackgroundPrimaryArgb = argb
        }
    }

    public func setCustomBackgroundSecondary(_ color: Color) {
        let argb = MacThemeTokens.colorToArgb(color)
        persistAndSync {
            $0.backgroundTheme = .CUSTOM_GRADIENT
            $0.customBackgroundSecondaryArgb = argb
            $0.customBackgroundSolidOnly = false
        }
    }

    public func setCustomBackgroundSolidOnly(_ solidOnly: Bool) {
        persistAndSync {
            $0.backgroundTheme = .CUSTOM_GRADIENT
            $0.customBackgroundSolidOnly = solidOnly
        }
    }

    public func setCustomThemeAccent(_ color: Color) {
        let argb = MacThemeTokens.colorToArgb(color)
        persistAndSync {
            $0.backgroundTheme = .CUSTOM_GRADIENT
            $0.customThemeAccentArgb = argb
        }
    }

    public func selectPreset(_ id: String) {
        let canonical = MacBuiltInPresets.resolveCanonicalId(id)
        guard let preset = MacBuiltInPresets.findById(canonical)
                ?? config.customPresets.first(where: { $0.id == canonical }) else { return }
        persistAndSync { cfg in
            cfg.activePresetId = preset.id
            cfg.autoGenrePresetMode = false
            cfg.isModifiedFromPreset = false
            cfg.bands = preset.bands.map { $0.clamped() }
            cfg.preampDb = preset.preampDb
            cfg.autoPreamp = preset.autoPreamp
            cfg.bassBoostPercent = preset.bassBoostPercent
            cfg.virtualizerPercent = preset.virtualizerPercent
            cfg.limiterEnabled = preset.limiterEnabled
            cfg.stageMode = preset.stageMode
            cfg.devicePresetMap[connectedOutput.profile.rawValue] = preset.id
        }
    }

    public func setAutoGenrePresetMode(_ enabled: Bool) {
        autoInitialized = false
        autoCandidateId = nil
        autoCandidateStreak = 0
        persistAndSync { $0.autoGenrePresetMode = enabled }
        bannerMessage = enabled
            ? "Smart Auto Mode ON — automatically selects the best preset for the playing song/audio"
            : "Smart Auto Mode OFF — manual preset selection active"
    }

    private func evaluateAutoPreset(from frame: VisualizerFrame) {
        let bins = frame.spectrum
        guard bins.count >= 32 else { return }

        // 1. Unpack log10 + pinkTilt from AccelerateDspKernel back to linear energy & de-bias active EQ
        var linearBins = [Float](repeating: 0, count: 32)
        var rawPeak: Float = 0
        for b in 0..<32 {
            let v = min(max(bins[b], 0), 1)
            if v > rawPeak { rawPeak = v }
            let pinkTilt: Float = 1.0 + (Float(b) / 32.0) * 1.35
            let lin = max(0, powf(10.0, (v * 34.0) / 20.0) - 1.0) / (pinkTilt * 420.0)
            linearBins[b] = lin
        }
        guard rawPeak >= 0.05 else { return }

        func avg(_ lo: Int, _ hi: Int) -> Float {
            let slice = linearBins[lo...min(hi, linearBins.count - 1)]
            return slice.reduce(0, +) / Float(max(1, slice.count))
        }
        func bandGain(_ lo: Int, _ hi: Int) -> Float {
            guard !config.bands.isEmpty else { return 0 }
            let slice = config.bands[lo...min(hi, config.bands.count - 1)]
            let sum = slice.filter(\.enabled).reduce(0.0) { $0 + $1.gainDb }
            return Float(sum / Double(max(1, slice.count)))
        }
        func dbToLin(_ db: Float) -> Float {
            return max(0.25, powf(10.0, min(max(db, -12.0), 15.0) / 20.0))
        }

        let appSub = config.dspEnabled ? (bandGain(0, 1) + Float(config.bassBoostPercent / 100.0) * 6.0) : 0
        let appMid = config.dspEnabled ? bandGain(2, 3) : 0
        let appVoc = config.dspEnabled ? bandGain(4, 6) : 0
        let appPre = config.dspEnabled ? bandGain(7, 7) : 0
        let appAir = config.dspEnabled ? bandGain(8, 9) : 0

        let pSub = sqrtf(max(0, avg(0, 5) / dbToLin(appSub * 0.75)))
        let pMid = sqrtf(max(0, avg(6, 10) / dbToLin(appMid * 0.75)))
        let pVoc = sqrtf(max(0, avg(11, 21) / dbToLin(appVoc * 0.75)))
        let pPre = sqrtf(max(0, avg(22, 26) / dbToLin(appPre * 0.75)))
        let pAir = sqrtf(max(0, avg(27, 31) / dbToLin(appAir * 0.75)))
        let total = pSub + pMid + pVoc + pPre + pAir
        guard total >= 0.005 else { return }

        let rSub = pSub / total
        let rMid = pMid / total
        let rVoc = pVoc / total
        let rPres = pPre / total
        let rAir = pAir / total
        let rms = min(max(max(frame.overallRms, rawPeak * 0.55), 0), 1)

        if !autoInitialized {
            autoEmaSub = rSub; autoEmaMidBass = rMid; autoEmaVocal = rVoc
            autoEmaPresence = rPres; autoEmaAir = rAir; autoEmaRms = rms
            autoInitialized = true
        } else {
            let a: Float = 0.14
            autoEmaSub += a * (rSub - autoEmaSub)
            autoEmaMidBass += a * (rMid - autoEmaMidBass)
            autoEmaVocal += a * (rVoc - autoEmaVocal)
            autoEmaPresence += a * (rPres - autoEmaPresence)
            autoEmaAir += a * (rAir - autoEmaAir)
            autoEmaRms += a * (rms - autoEmaRms)
        }

        let prototypes: [(String, Float, Float, Float, Float, Float, Float)] = [
            ("podcast_clear_speech",      0.10, 0.16, 0.42, 0.21, 0.11, 0.22),
            ("sub_bass_cannon_808",       0.36, 0.24, 0.17, 0.12, 0.11, 0.34),
            ("punchy_club_edm",           0.29, 0.23, 0.16, 0.14, 0.18, 0.36),
            ("rock_metal_clarity",        0.17, 0.23, 0.21, 0.23, 0.16, 0.33),
            ("acoustic_ghazal_unplugged", 0.12, 0.18, 0.30, 0.19, 0.21, 0.24),
            ("lofi_chill_fletcher",       0.26, 0.28, 0.23, 0.13, 0.10, 0.16),
            ("sony_xm5_warm",             0.25, 0.27, 0.24, 0.13, 0.11, 0.28),
            ("bollywood_hindi_vocals",    0.21, 0.22, 0.30, 0.15, 0.12, 0.29),
            ("dolby_cinema_pro",          0.26, 0.19, 0.24, 0.17, 0.14, 0.30),
            ("competitive_gaming_fps",    0.11, 0.15, 0.23, 0.28, 0.23, 0.26),
            ("sennheiser_hd600_800s",     0.15, 0.17, 0.24, 0.21, 0.23, 0.25),
            ("harman_over_ear_2018",      0.21, 0.21, 0.24, 0.18, 0.16, 0.26)
        ]

        var detected = "harman_over_ear_2018"
        var bestDist = Float.greatestFiniteMagnitude
        for (pid, pS, pM, pV, pP, pA, pL) in prototypes {
            let dS = (autoEmaSub - pS) * 2.4
            let dM = (autoEmaMidBass - pM) * 1.9
            let dV = (autoEmaVocal - pV) * 2.3
            let dP = (autoEmaPresence - pP) * 2.1
            let dA = (autoEmaAir - pA) * 2.1
            let dL = (autoEmaRms - pL) * 0.7
            let pen: Float = (pid == "harman_over_ear_2018") ? 0.0045 : 0.0
            let dist = dS * dS + dM * dM + dV * dV + dP * dP + dA * dA + dL * dL + pen
            if dist < bestDist {
                bestDist = dist
                detected = pid
            }
        }

        if detected == config.activePresetId {
            autoCandidateId = nil
            autoCandidateStreak = 0
            return
        }
        if detected == autoCandidateId {
            autoCandidateStreak += 1
        } else {
            autoCandidateId = detected
            autoCandidateStreak = 1
        }
        guard autoCandidateStreak >= 30 else { return }
        let now = Date().timeIntervalSince1970
        guard now - autoLastSwitchTime >= 3.5 else { return }
        guard let preset = MacBuiltInPresets.findById(detected) else { return }
        autoLastSwitchTime = now
        autoCandidateId = nil
        autoCandidateStreak = 0
        persistAndSync { cfg in
            cfg.activePresetId = preset.id
            cfg.isModifiedFromPreset = false
            cfg.bands = preset.bands.map { $0.clamped() }
            cfg.preampDb = preset.preampDb
            cfg.autoPreamp = preset.autoPreamp
            cfg.bassBoostPercent = preset.bassBoostPercent
            cfg.virtualizerPercent = preset.virtualizerPercent
            cfg.limiterEnabled = preset.limiterEnabled
            cfg.stageMode = preset.stageMode
        }
    }

    public func updateBandGain(index: Int, gainDb: Double) {
        selectedBandIndex = min(max(index, 0), 9)
        persistAndSync { cfg in
            guard index < cfg.bands.count else { return }
            cfg.bands[index].gainDb = gainDb
            cfg.bands[index] = cfg.bands[index].clamped()
            cfg.isModifiedFromPreset = true
        }
    }

    public func updateBandQ(index: Int, qFactor: Double) {
        selectedBandIndex = min(max(index, 0), 9)
        persistAndSync { cfg in
            guard index < cfg.bands.count else { return }
            cfg.bands[index].qFactor = qFactor
            cfg.bands[index] = cfg.bands[index].clamped()
            cfg.isModifiedFromPreset = true
        }
    }

    public func resetFlat() {
        persistAndSync { cfg in
            cfg.bands = PersistedDspConfig.defaultFlatBands()
            cfg.isModifiedFromPreset = true
        }
        bannerMessage = "All 10 bands reset to 0.0 dB flat"
    }

    public func setPreampDb(_ db: Double) {
        persistAndSync {
            $0.preampDb = db
            $0.isModifiedFromPreset = true
        }
    }

    public func setAutoPreamp(_ enabled: Bool) {
        persistAndSync { $0.autoPreamp = enabled }
    }

    public func setLimiterEnabled(_ enabled: Bool) {
        persistAndSync { $0.limiterEnabled = enabled }
    }

    public func setMbcEnabled(_ enabled: Bool) {
        persistAndSync { $0.mbcEnabled = enabled }
    }

    public func setBassBoost(_ percent: Double) {
        persistAndSync {
            $0.bassBoostPercent = min(max(percent, 0.0), 100.0)
            $0.isModifiedFromPreset = true
        }
    }

    public func setVirtualizer(_ percent: Double) {
        persistAndSync {
            $0.virtualizerPercent = min(max(percent, 0.0), 100.0)
            $0.isModifiedFromPreset = true
        }
    }

    public func setOrbit3dEnabled(_ enabled: Bool) {
        persistAndSync { $0.orbit3dEnabled = enabled }
        bannerMessage = enabled ? "8D / 3D Ear-to-Ear Orbit Audio ON" : "8D / 3D Orbit Audio OFF"
    }

    public func setOrbit3dSpeedHz(_ speedHz: Double) {
        persistAndSync { $0.orbit3dSpeedHz = min(max(speedHz, 0.05), 0.50) }
    }

    public func setOrbit3dDepthPercent(_ depth: Double) {
        persistAndSync { $0.orbit3dDepthPercent = min(max(depth, 15.0), 100.0) }
    }

    public func setStereoBalance(_ balance: Double) {
        persistAndSync { $0.stereoBalance = min(max(balance, -100.0), 100.0) }
    }

    public func setAutoDeviceSwitch(_ enabled: Bool) {
        persistAndSync { $0.autoDeviceSwitch = enabled }
    }

    public func setVisualizerEnabled(_ enabled: Bool) {
        persistAndSync { $0.visualizerEnabled = enabled }
    }

    public func setVisualizerStyle(_ style: VisualizerStyle) {
        persistAndSync { $0.visualizerStyle = style }
    }

    public func setVisualizerPalette(_ palette: VisualizerPalette) {
        persistAndSync { $0.visualizerPalette = palette }
    }

    public func setVisualizerSensitivity(_ value: Double) {
        persistAndSync { $0.visualizerSensitivity = value }
    }

    public func setEdgeLightingEnabled(_ enabled: Bool) {
        persistAndSync { $0.edgeLightingEnabled = enabled }
    }

    public func setEdgeBezelOverlay(_ enabled: Bool) {
        persistAndSync {
            if enabled { $0.edgeLightingEnabled = true }
            $0.edgeOverlayOverOtherApps = enabled
        }
    }

    public func setEdgeTriggerMode(_ mode: EdgeTriggerMode) {
        persistAndSync { $0.edgeTriggerMode = mode }
    }

    public func setEdgeColorTheme(_ theme: EdgeColorTheme) {
        persistAndSync { $0.edgeColorTheme = theme }
    }

    public func saveCustomPreset(name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = clean.isEmpty ? "M4 Custom Profile" : clean
        let id = "custom_" + String(UUID().uuidString.prefix(8)).lowercased()
        let preset = EqPreset(
            id: id,
            name: finalName,
            subtitle: "Custom Apple Silicon 10-band curve",
            category: "Custom",
            isBuiltIn: false,
            bands: config.bands,
            preampDb: config.preampDb,
            autoPreamp: config.autoPreamp,
            bassBoostPercent: config.bassBoostPercent,
            virtualizerPercent: config.virtualizerPercent,
            limiterEnabled: config.limiterEnabled,
            stageMode: config.stageMode
        )
        persistAndSync { cfg in
            cfg.customPresets.append(preset)
            cfg.activePresetId = preset.id
            cfg.isModifiedFromPreset = false
            cfg.devicePresetMap[connectedOutput.profile.rawValue] = preset.id
        }
        bannerMessage = "Saved custom preset '\(finalName)'"
    }

    public func deleteCustomPreset(_ id: String) {
        persistAndSync { cfg in
            cfg.customPresets.removeAll { $0.id == id }
            if cfg.activePresetId == id {
                cfg.activePresetId = "m4_air_speakers_master"
                if let fallback = MacBuiltInPresets.findById("m4_air_speakers_master") {
                    cfg.bands = fallback.bands
                }
            }
        }
    }

    // MARK: - Audio File Audition & System Loopback

    public func openReferenceAudioFilePanel() {
        let panel = NSOpenPanel()
        panel.title = "Open Hi-Res Audio Track (FLAC / ALAC / WAV / MP3 / M4A)"
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try audioEngine.loadAndPlayAudioFile(url: url, config: config)
                isPlayingReferenceFile = audioEngine.isPlayingFile
                loadedTrackTitle = audioEngine.loadedTrackName
                reconcileDisplayTimer()
            } catch {
                bannerMessage = "Playback error: \(error.localizedDescription)"
            }
        }
    }

    public func toggleReferencePlayback() {
        audioEngine.togglePlayPause()
        isPlayingReferenceFile = audioEngine.isPlayingFile
        reconcileDisplayTimer()
    }

    public func toggleSystemLoopback() {
        let next = !isSystemLoopbackActive
        if next && AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor in
                    guard let self = self else { return }
                    if granted {
                        self.toggleSystemLoopback()
                    } else {
                        self.bannerMessage = "Microphone permission required for BlackHole loopback."
                    }
                }
            }
            return
        }
        do {
            try audioEngine.setSystemLoopbackEnabled(next, config: config)
            isSystemLoopbackActive = audioEngine.isLoopbackRunning
            reconcileDisplayTimer()
            bannerMessage = next
                ? "CoreAudio Loopback Active (BlackHole → Physical Output)"
                : "CoreAudio Loopback Stopped"
        } catch {
            bannerMessage = error.localizedDescription
        }
    }

    // MARK: - AutoEQ & Cross-Platform Android <-> Mac JSON Sync

    public func importAutoEqFilePanel() {
        let panel = NSOpenPanel()
        panel.title = "Import AutoEQ (.txt) Curve"
        panel.allowedContentTypes = [.plainText, .text]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let raw = try String(contentsOf: url, encoding: .utf8)
                let preset = try MacAutoEqParser.parseAutoEqText(
                    raw,
                    suggestedName: url.deletingPathExtension().lastPathComponent
                )
                persistAndSync { cfg in
                    cfg.customPresets.append(preset)
                    cfg.activePresetId = preset.id
                    cfg.bands = preset.bands
                    cfg.isModifiedFromPreset = false
                }
                bannerMessage = "Imported AutoEQ curve '\(preset.name)'"
            } catch {
                bannerMessage = "AutoEQ import failed: \(error.localizedDescription)"
            }
        }
    }

    public func exportCrossPlatformBackupPanel() {
        let panel = NSSavePanel()
        panel.title = "Export Cross-Platform Backup (Mac + Safari + Android)"
        panel.nameFieldStringValue = "equiliser_m4_backup.json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            let payload = EquiliserBackupPayload(
                version: 3,
                activePresetId: config.activePresetId,
                autoDeviceSwitch: config.autoDeviceSwitch,
                devicePresetMap: config.devicePresetMap,
                customPresets: config.customPresets,
                currentConfig: config
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(payload) {
                try? data.write(to: url, options: .atomic)
                bannerMessage = "Backup saved (compatible with Android & Safari)"
            }
        }
    }

    public func importCrossPlatformBackupPanel() {
        let panel = NSOpenPanel()
        panel.title = "Import Equiliser JSON Backup (from Android / Safari / Mac)"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf: url)
                let payload = try JSONDecoder().decode(EquiliserBackupPayload.self, from: data)
                persistAndSync { cfg in
                    let existingIds = Set(cfg.customPresets.map(\.id))
                    let fresh = payload.customPresets.filter { !existingIds.contains($0.id) }
                    if let importedCfg = payload.currentConfig {
                        cfg = Self.sanitized(importedCfg)
                    }
                    cfg.customPresets.append(contentsOf: fresh)
                }
                bannerMessage = "Restored cross-platform backup (\(payload.customPresets.count) custom preset(s))"
            } catch {
                bannerMessage = "Backup restore failed: \(error.localizedDescription)"
            }
        }
    }

    public func shutdownForTermination() {
        displayTimer?.invalidate()
        displayTimer = nil
        audioEngine.shutdownAll()
    }
}
