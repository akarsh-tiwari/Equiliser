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

/// Isolated ObservableObject for visualizer and edge-glow telemetry updates.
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
    @Published public private(set) var isAutoIdleSleeping: Bool = false
    @Published public private(set) var isAppNapActive: Bool = true
    @Published public private(set) var loadedTrackTitle: String?
    @Published public private(set) var availableDevices: [AudioDeviceDescriptor] = []
    @Published public private(set) var activeAudioProcesses: [AudioAppProcessInfo] = []
    @Published public private(set) var physicalOutputOptions: [(uid: String, name: String)] = []
    @Published public private(set) var adaptiveModeLabel: String = "Studio Reference Baseline"
    @Published public private(set) var adaptiveBandOffsetsDb: [Double] = Array(repeating: 0.0, count: 10)
    @Published public var showSetupGuideSheet: Bool = false
    @Published public var setupGuideHighlightPermission: Bool = false

    private var audioEngine: CoreAudioSystemEngine!
    private let hotkeyManager = GlobalHotkeyManager()
    private var displayTimer: Timer?
    private var currentTimerMode: Int = 0 // 0=off, 1=15Hz visual, 2=4Hz auto-only, 3=1Hz silent sleep probe
    private var isDisplayAwake: Bool = true
    private let configFileURL: URL
    private var autoEmaSub: Float = 0.20
    private var autoEmaMidBass: Float = 0.20
    private var autoEmaVocal: Float = 0.22
    private var autoEmaPresence: Float = 0.20
    private var autoEmaAir: Float = 0.18
    private var autoEmaRms: Float = 0.30
    private var autoEmaCrest: Float = 0.30
    private var autoEmaCentroid: Float = 0.45
    private var autoInitialized: Bool = false
    private var adaptiveCommittedOffsets: [Double] = Array(repeating: 0.0, count: 10)
    private var autoTickCounter: Int = 0
    private var silentLoopbackFrameCount: Int = 0
    private var pendingAutoPresetId: String?
    private var pendingAutoPresetVotes: Int = 0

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

    /// Bands shown in the Frequency Response graph & sliders.
    public var displayBands: [EqBandConfig] {
        config.bands
    }

    public var effectivePreampDb: Double {
        BiquadTransferMath.effectivePreampDb(
            manualPreampDb: config.preampDb,
            autoPreamp: config.autoPreamp,
            bands: displayBands,
            bassBoostPercent: config.bassBoostPercent,
            autoEqProfileId: config.autoEqProfileId
        )
    }

    public var maxBoostDb: Double {
        BiquadTransferMath.maxPositivePeakDb(
            bands: displayBands,
            bassBoostPercent: config.bassBoostPercent,
            autoEqProfileId: config.autoEqProfileId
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
        self.audioEngine.onIdleSleepChanged = { [weak self] sleeping in
            Task { @MainActor in
                guard let self = self else { return }
                self.isAutoIdleSleeping = sleeping
                if sleeping {
                    self.isAppNapActive = true
                    self.visualizerModel.frame = VisualizerFrame()
                }
                self.reconcileDisplayTimer()
            }
        }
        self.audioEngine.onAudioProcessesChanged = { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                self.activeAudioProcesses = self.audioEngine.listActiveAudioProcesses()
            }
        }
        self.audioEngine.onTapHealthFailure = { [weak self] message in
            Task { @MainActor in
                guard let self = self else { return }
                self.isSystemLoopbackActive = false
                self.setupGuideHighlightPermission = true
                self.showSetupGuideSheet = true
                self.reconcileDisplayTimer()
                self.bannerMessage = message
            }
        }
        self.audioEngine.onAudioCapturePermissionRequired = { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                // Non-blocking hint: do not shut down running DSP or hijack the screen with a red modal,
                // because paused browsers/apps can emit silent frames while permission is already granted.
                self.bannerMessage = "DSP waiting for live audio — if Mac sound is silent, enable 'System Audio Recording Only' & relaunch Equiliser DSP."
            }
        }
        self.audioEngine.onActiveAudioSignalConfirmed = { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                self.setupGuideHighlightPermission = false
                if let msg = self.bannerMessage, msg.localizedCaseInsensitiveContains("Audio Recording") {
                    self.bannerMessage = "Driverless CoreAudio Process Tap Active (Live Signal Flowing)"
                }
            }
        }

        let currentOut = audioEngine.inspectCurrentOutput()
        self.connectedOutput = currentOut
        self.availableDevices = audioEngine.listAudioDevices()
        self.physicalOutputOptions = audioEngine.listPhysicalOutputDevices()
        self.activeAudioProcesses = audioEngine.listActiveAudioProcesses()
        if config.autoGenrePresetMode {
            self.adaptiveModeLabel = "Auto • Listening..."
        }
        audioEngine.syncParameters(config)
        registerHotkeys()
        reconcileDisplayTimer()
        if !config.hasCompletedOnboarding {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showSetupGuideSheet = true
            }
        }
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
        copy.binauralRoomSizePercent = min(max(copy.binauralRoomSizePercent, 0.0), 100.0)
        copy.binauralSurroundIntensityPercent = min(max(copy.binauralSurroundIntensityPercent, 0.0), 100.0)
        copy.subBassPunchPercent = min(max(copy.subBassPunchPercent, 0.0), 100.0)
        copy.fidelityEnhancerPercent = min(max(copy.fidelityEnhancerPercent, 0.0), 100.0)
        // Strip stale private tap UIDs saved by earlier runs from perAppRules
        var cleanedRules: [String: PerAppAudioRule] = [:]
        for (k, var rule) in copy.perAppRules {
            if let uid = rule.outputDeviceUID, uid.hasPrefix("com.equiliser.dsp.mac.tap.") {
                rule.outputDeviceUID = nil
            }
            let hasOverride = rule.isMuted ||
                abs(rule.volumeMultiplier - 1.0) > 0.02 ||
                rule.outputDeviceUID != nil ||
                rule.eqPresetId != nil ||
                rule.bypassEq
            if hasOverride {
                cleanedRules[k] = rule
            }
        }
        copy.perAppRules = cleanedRules
        return copy
    }

    private func persistAndSync(_ mutate: (inout PersistedDspConfig) -> Void) {
        var next = config
        mutate(&next)
        next = Self.sanitized(next)
        let devKey = connectedOutput.deviceName
        if !devKey.isEmpty && !connectedOutput.isVirtualLoopback {
            next.deviceProfileMemory[devKey] = DeviceAudioMemory(
                deviceKey: devKey,
                activePresetId: next.activePresetId,
                bands: next.bands,
                preampDb: next.preampDb,
                autoPreamp: next.autoPreamp,
                bassBoostPercent: next.bassBoostPercent,
                virtualizerPercent: next.virtualizerPercent,
                autoEqProfileId: next.autoEqProfileId,
                binaural3dEnabled: next.binaural3dEnabled,
                binauralRoomSizePercent: next.binauralRoomSizePercent,
                binauralSurroundIntensityPercent: next.binauralSurroundIntensityPercent,
                subBassPunchPercent: next.subBassPunchPercent,
                fidelityEnhancerPercent: next.fidelityEnhancerPercent,
                nightModeEnabled: next.nightModeEnabled,
                orbit3dEnabled: next.orbit3dEnabled
            )
        }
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

    public func setDisplayAwake(_ awake: Bool) {
        guard isDisplayAwake != awake else { return }
        isDisplayAwake = awake
        if !awake {
            visualizerModel.frame = VisualizerFrame()
        }
        reconcileDisplayTimer()
    }

    public func refreshUiActivityState() {
        reconcileDisplayTimer()
    }

    /// Adaptive UI and DSP telemetry timer scheduler.
    private func reconcileDisplayTimer() {
        let audioSourceRunning = isPlayingReferenceFile || (isSystemLoopbackActive && !isAutoIdleSleeping)
        let hasVisibleWindow = isDisplayAwake && NSApp.windows.contains {
            $0.isVisible && !$0.isMiniaturized && $0.canBecomeMain && $0.occlusionState.contains(.visible)
        }
        let needsVisualUi = isDisplayAwake && (
            (hasVisibleWindow && (config.visualizerEnabled || config.edgeLightingEnabled)) ||
            (config.edgeLightingEnabled && config.edgeOverlayOverOtherApps)
        )
        let needsAutoAdaptive = config.dspEnabled && config.autoGenrePresetMode
        let needAnyTimer = audioSourceRunning && (needsVisualUi || needsAutoAdaptive)

        guard needAnyTimer else {
            stopDisplayTimer()
            silentLoopbackFrameCount = 0
            autoTickCounter = 0
            visualizerModel.frame = VisualizerFrame()
            isAppNapActive = !audioSourceRunning
            audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: audioSourceRunning)
            return
        }

        let audioNow = audioEngine.kernel.isAudioCurrentlyActive()
        let desiredMode: Int
        if !audioNow && silentLoopbackFrameCount > 15 {
            desiredMode = 3
        } else if needsVisualUi {
            desiredMode = 1
        } else {
            desiredMode = 2
        }

        if desiredMode == currentTimerMode && displayTimer != nil {
            return
        }

        displayTimer?.invalidate()
        displayTimer = nil
        currentTimerMode = desiredMode

        let interval: TimeInterval
        let tolerance: TimeInterval
        switch desiredMode {
        case 1:
            interval = 1.0 / 12.0
            tolerance = 0.03
        case 2:
            interval = 1.0
            tolerance = 0.35
        default:
            interval = 2.0
            tolerance = 0.75
        }

        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleSchedulerTick()
            }
        }
        timer.tolerance = tolerance
        displayTimer = timer
    }

    private func stopDisplayTimer() {
        displayTimer?.invalidate()
        displayTimer = nil
        currentTimerMode = 0
    }

    private func handleSchedulerTick() {
        let hasVisibleWindow = isDisplayAwake && NSApp.windows.contains {
            $0.isVisible && !$0.isMiniaturized && $0.canBecomeMain && $0.occlusionState.contains(.visible)
        }
        let needsUiFrame = isDisplayAwake && (
            (hasVisibleWindow && (config.visualizerEnabled || config.edgeLightingEnabled)) ||
            (config.edgeLightingEnabled && config.edgeOverlayOverOtherApps)
        )
        let needsAutoAdaptive = config.dspEnabled && config.autoGenrePresetMode

        if currentTimerMode == 3 {
            if audioEngine.kernel.isAudioCurrentlyActive() {
                silentLoopbackFrameCount = 0
                isAppNapActive = false
                reconcileDisplayTimer()
            }
            return
        }

        autoTickCounter &+= 1
        var isActiveAudio = audioEngine.kernel.isAudioCurrentlyActive()

        if needsUiFrame && isActiveAudio {
            let snap = audioEngine.kernel.snapshotVisualizerFrame()
            isActiveAudio = snap.isAudioActive
            if isActiveAudio {
                visualizerModel.frame = snap
            }
        } else if needsUiFrame && silentLoopbackFrameCount == 0 {
            visualizerModel.frame = VisualizerFrame()
        }

        let shouldRunAutoStep = needsAutoAdaptive && (currentTimerMode == 2 || autoTickCounter % 10 == 0)
        if shouldRunAutoStep {
            if isActiveAudio {
                let preFeatures = audioEngine.kernel.snapshotPreEqFeatures()
                evaluateAutoAdaptiveEq(from: preFeatures)
            } else {
                relaxAdaptiveTowardStudioBaseline()
            }
        }

        if !isActiveAudio {
            silentLoopbackFrameCount += 1
            if silentLoopbackFrameCount > 20 {
                if !isAppNapActive {
                    isAppNapActive = true
                    visualizerModel.frame = VisualizerFrame()
                    audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: false)
                }
                // Drop down to 1 Hz zero-FFT standby probe until audio resumes
                reconcileDisplayTimer()
            }
        } else {
            silentLoopbackFrameCount = 0
            if isAppNapActive {
                isAppNapActive = false
                audioEngine.enforceStrictAppNapWhenSilent(isAudioSignalActive: true)
            }
            // Dynamically switch between 15 Hz visual and 4 Hz auto-only if window visibility changed
            let expectedMode = needsUiFrame ? 1 : 2
            if currentTimerMode != expectedMode {
                reconcileDisplayTimer()
            }
        }
    }

    private func handleOutputRouteChange(_ output: ConnectedMacOutput) {
        let previousDeviceName = connectedOutput.deviceName
        let previousProfile = connectedOutput.profile
        connectedOutput = output
        availableDevices = audioEngine.listAudioDevices()
        physicalOutputOptions = audioEngine.listPhysicalOutputDevices()
        guard !output.isVirtualLoopback else { return }

        if config.autoGenrePresetMode {
            // Initialize cleanly to Studio Reference Baseline whenever a new audio device connects
            resetAdaptiveToStudioBaseline(applyToEngine: true)
            return
        }
        guard config.autoDeviceSwitch,
              previousDeviceName != output.deviceName || previousProfile != output.profile else { return }

        if let memory = config.deviceProfileMemory[output.deviceName] {
            persistAndSync { cfg in
                cfg.activePresetId = memory.activePresetId
                cfg.bands = memory.bands
                cfg.preampDb = memory.preampDb
                cfg.autoPreamp = memory.autoPreamp
                cfg.bassBoostPercent = memory.bassBoostPercent
                cfg.virtualizerPercent = memory.virtualizerPercent
                cfg.autoEqProfileId = memory.autoEqProfileId
                cfg.binaural3dEnabled = memory.binaural3dEnabled
                cfg.binauralRoomSizePercent = memory.binauralRoomSizePercent
                cfg.binauralSurroundIntensityPercent = memory.binauralSurroundIntensityPercent
                cfg.subBassPunchPercent = memory.subBassPunchPercent
                cfg.fidelityEnhancerPercent = memory.fidelityEnhancerPercent
                cfg.nightModeEnabled = memory.nightModeEnabled
                cfg.orbit3dEnabled = memory.orbit3dEnabled
            }
            bannerMessage = "Restored saved profile for \(output.deviceName)"
            return
        }

        persistAndSync { cfg in
            cfg.autoEqProfileId = nil
        }
        let targetId = config.devicePresetMap[output.profile.rawValue] ?? output.profile.defaultPresetId
        selectPreset(targetId)
        bannerMessage = "Switched to '\(activePreset?.name ?? targetId)' for \(output.deviceName)"
    }

    // MARK: - User Actions & Global Hotkeys

    private func registerHotkeys() {
        hotkeyManager.register(bindings: config.globalHotkeys) { [weak self] action in
            Task { @MainActor in
                guard let self = self else { return }
                switch action {
                case .toggleBypass:
                    self.setDspEnabled(!self.config.dspEnabled)
                    self.bannerMessage = self.config.dspEnabled ? "Equiliser DSP Enabled" : "Equiliser Bypassed"
                case .toggleSurround:
                    self.setBinaural3dEnabled(!self.config.binaural3dEnabled)
                    self.bannerMessage = self.config.binaural3dEnabled ? "3D Binaural Surround ON" : "3D Binaural Surround OFF"
                case .toggleNightMode:
                    self.setNightModeEnabled(!self.config.nightModeEnabled)
                    self.bannerMessage = self.config.nightModeEnabled ? "Night Mode ON (Dialogue Boost)" : "Night Mode OFF"
                case .cyclePreset:
                    self.cycleNextPreset()
                }
            }
        }
    }

    public func setGlobalHotkeysEnabled(_ enabled: Bool) {
        persistAndSync { $0.globalHotkeys.enabled = enabled }
        registerHotkeys()
    }

    public func cycleNextPreset() {
        let presets = allPresets
        guard !presets.isEmpty else { return }
        let idx = presets.firstIndex(where: { $0.id == config.activePresetId }) ?? -1
        let next = presets[(idx + 1) % presets.count]
        selectPreset(next.id)
        bannerMessage = "Preset: \(next.name)"
    }

    // MARK: - Spatial & Harmonic DSP Controls

    public func setBinaural3dEnabled(_ enabled: Bool) {
        persistAndSync { $0.binaural3dEnabled = enabled }
    }

    public func setBinauralRoomSize(_ percent: Double) {
        persistAndSync { $0.binauralRoomSizePercent = percent }
    }

    public func setBinauralSurroundIntensity(_ percent: Double) {
        persistAndSync { $0.binauralSurroundIntensityPercent = percent }
    }

    public func setSubBassPunch(_ percent: Double) {
        persistAndSync { $0.subBassPunchPercent = percent }
    }

    public func setFidelityEnhancer(_ percent: Double) {
        persistAndSync { $0.fidelityEnhancerPercent = percent }
    }

    public func setNightModeEnabled(_ enabled: Bool) {
        persistAndSync { $0.nightModeEnabled = enabled }
    }

    // MARK: - AutoEQ Calibration & Per-App Mixer

    public func selectAutoEqProfile(_ id: String?) {
        persistAndSync { $0.autoEqProfileId = id }
        if let profile = AutoEqDatabase.profile(forId: id) {
            bannerMessage = "AutoEQ Calibration: \(profile.displayName)"
        } else {
            bannerMessage = "AutoEQ Headphone Calibration Off"
        }
    }

    public func refreshAudioProcesses() {
        activeAudioProcesses = audioEngine.listActiveAudioProcesses()
        physicalOutputOptions = audioEngine.listPhysicalOutputDevices()
    }

    public func updatePerAppRule(
        bundleId: String,
        displayName: String,
        volumeMultiplier: Double? = nil,
        isMuted: Bool? = nil,
        outputDeviceUID: String?? = nil,
        eqPresetId: String?? = nil,
        bypassEq: Bool? = nil
    ) {
        persistAndSync { cfg in
            var rule = cfg.perAppRules[bundleId] ?? PerAppAudioRule(key: bundleId, displayName: displayName)
            rule.displayName = displayName
            if let v = volumeMultiplier { rule.volumeMultiplier = min(max(v, 0.0), 2.0) }
            if let m = isMuted { rule.isMuted = m }
            if let out = outputDeviceUID { rule.outputDeviceUID = out }
            if let eq = eqPresetId { rule.eqPresetId = eq }
            if let by = bypassEq { rule.bypassEq = by }
            cfg.perAppRules[bundleId] = rule
        }
    }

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
            ? "Menu Bar Mode ON (closing window hides Dock icon & keeps DSP active in Menu Bar)"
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
        audioEngine.clearAdaptiveBandOffsets()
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
        pendingAutoPresetId = nil
        pendingAutoPresetVotes = 0
        audioEngine.clearAdaptiveBandOffsets()
        persistAndSync { $0.autoGenrePresetMode = enabled }
        if enabled {
            adaptiveModeLabel = "Analyzing Live Song..."
            let features = audioEngine.kernel.snapshotPreEqFeatures()
            if features.isActive {
                evaluateAutoAdaptiveEq(from: features)
            }
        } else {
            adaptiveModeLabel = activePreset?.name ?? "Manual Preset"
        }
        bannerMessage = enabled
            ? "Smart Auto Preset ON — automatically picks the matching preset per song"
            : "Smart Auto Preset OFF — locked to selected preset"
    }

    private func resetAdaptiveToStudioBaseline(applyToEngine: Bool) {
        autoInitialized = false
        pendingAutoPresetId = nil
        pendingAutoPresetVotes = 0
        adaptiveModeLabel = config.autoGenrePresetMode ? "Listening for Song..." : (activePreset?.name ?? "Manual")
    }

    private func relaxAdaptiveTowardStudioBaseline() {
        if config.autoGenrePresetMode && pendingAutoPresetId == nil {
            let currentName = activePreset?.name ?? "Auto"
            let nextLabel = "Standby (\(currentName))"
            if adaptiveModeLabel != nextLabel {
                adaptiveModeLabel = nextLabel
            }
        }
    }

    /// Classifies real-time Pre-EQ spectral features into the matching built-in preset
    /// with EMA smoothing + 2-vote dwell hysteresis (~2s) to prevent rapid jitter on single beats.
    private func evaluateAutoAdaptiveEq(from features: PreEqAudioFeatures) {
        guard features.isActive else {
            relaxAdaptiveTowardStudioBaseline()
            return
        }

        if !autoInitialized {
            autoEmaSub = features.sub
            autoEmaMidBass = features.midBass
            autoEmaVocal = features.vocal
            autoEmaPresence = features.presence
            autoEmaAir = features.air
            autoEmaRms = features.rms
            autoEmaCrest = features.crest
            autoEmaCentroid = features.centroid
            autoInitialized = true
        } else {
            let a: Float = 0.36
            autoEmaSub += a * (features.sub - autoEmaSub)
            autoEmaMidBass += a * (features.midBass - autoEmaMidBass)
            autoEmaVocal += a * (features.vocal - autoEmaVocal)
            autoEmaPresence += a * (features.presence - autoEmaPresence)
            autoEmaAir += a * (features.air - autoEmaAir)
            autoEmaRms += a * (features.rms - autoEmaRms)
            autoEmaCrest += a * (features.crest - autoEmaCrest)
            autoEmaCentroid += a * (features.centroid - autoEmaCentroid)
        }

        let targetId = classifySongPresetId()
        guard let matchedPreset = MacBuiltInPresets.findById(targetId) else { return }

        if matchedPreset.id == config.activePresetId {
            pendingAutoPresetId = nil
            pendingAutoPresetVotes = 0
            let expectedLabel = "Auto • \(matchedPreset.name)"
            if adaptiveModeLabel != expectedLabel {
                adaptiveModeLabel = expectedLabel
            }
            return
        }

        if pendingAutoPresetId == matchedPreset.id {
            pendingAutoPresetVotes += 1
        } else {
            pendingAutoPresetId = matchedPreset.id
            pendingAutoPresetVotes = 1
        }

        // Switch immediately when starting from standby/listening or after 2 confirming ticks (~1.7s) mid-playback
        let requiredVotes = (adaptiveModeLabel.contains("Analyzing") || adaptiveModeLabel.contains("Listening") || adaptiveModeLabel.contains("Standby")) ? 1 : 2
        if pendingAutoPresetVotes >= requiredVotes {
            pendingAutoPresetId = nil
            pendingAutoPresetVotes = 0
            applyAutoDetectedPreset(matchedPreset)
        }
    }

    private func classifySongPresetId() -> String {
        let sub = Double(autoEmaSub)
        let mid = Double(autoEmaMidBass)
        let voc = Double(autoEmaVocal)
        let pre = Double(autoEmaPresence)
        let air = Double(autoEmaAir)
        let rms = Double(autoEmaRms)
        let crest = Double(autoEmaCrest)

        // Prototype-distance matching against calibrated 5-band + dynamics song archetypes
        let prototypes: [(id: String, target: (Double, Double, Double, Double, Double, Double, Double))] = [
            ("sub_bass_cannon_808",       (0.46, 0.24, 0.12, 0.10, 0.08, 0.55, 0.55)),
            ("punchy_club_edm",           (0.32, 0.20, 0.14, 0.16, 0.18, 0.60, 0.50)),
            ("rock_metal_clarity",        (0.10, 0.22, 0.20, 0.30, 0.18, 0.62, 0.48)),
            ("podcast_clear_speech",      (0.05, 0.14, 0.54, 0.22, 0.05, 0.35, 0.32)),
            ("acoustic_ghazal_unplugged", (0.06, 0.15, 0.26, 0.24, 0.29, 0.34, 0.30)),
            ("bollywood_hindi_vocals",    (0.12, 0.18, 0.30, 0.27, 0.13, 0.48, 0.35)),
            ("lofi_chill_fletcher",       (0.20, 0.34, 0.28, 0.12, 0.06, 0.22, 0.24)),
            ("dolby_cinema_pro",          (0.22, 0.18, 0.22, 0.19, 0.19, 0.45, 0.42))
        ]

        var scores = prototypes.map { entry -> (id: String, score: Double) in
            let t = entry.target
            let d2 =
                2.2 * (sub - t.0) * (sub - t.0) +
                1.4 * (mid - t.1) * (mid - t.1) +
                1.8 * (voc - t.2) * (voc - t.2) +
                1.8 * (pre - t.3) * (pre - t.3) +
                1.6 * (air - t.4) * (air - t.4) +
                0.35 * (rms - t.5) * (rms - t.5) +
                0.35 * (crest - t.6) * (crest - t.6)
            return (entry.id, -d2)
        }

        // Tiny sticky bonus prevents flip-flopping on borderline transitions without locking stale presets
        if let curIdx = scores.firstIndex(where: { $0.id == config.activePresetId }) {
            scores[curIdx].score += 0.004
        }

        return scores.max(by: { $0.score < $1.score })?.id ?? "m4_air_speakers_master"
    }

    private func applyAutoDetectedPreset(_ preset: EqPreset) {
        var next = config
        next.activePresetId = preset.id
        next.autoGenrePresetMode = true
        next.isModifiedFromPreset = false
        next.bands = preset.bands.map { $0.clamped() }
        next.preampDb = preset.preampDb
        next.autoPreamp = preset.autoPreamp
        next.bassBoostPercent = preset.bassBoostPercent
        next.virtualizerPercent = preset.virtualizerPercent
        next.limiterEnabled = preset.limiterEnabled
        next.stageMode = preset.stageMode
        self.config = next
        self.adaptiveModeLabel = "Auto • \(preset.name)"
        audioEngine.syncParameters(next)
    }

    public func updateBandGain(index: Int, gainDb: Double) {
        selectedBandIndex = min(max(index, 0), 9)
        if config.autoGenrePresetMode {
            audioEngine.clearAdaptiveBandOffsets()
        }
        persistAndSync { cfg in
            guard index < cfg.bands.count else { return }
            cfg.autoGenrePresetMode = false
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
        persistAndSync {
            $0.edgeColorTheme = theme
            if !$0.edgeLightingEnabled {
                $0.edgeLightingEnabled = true
            }
        }
    }

    public func setEdgeCustomColor(_ color: Color) {
        let argb = MacThemeTokens.colorToArgb(color)
        persistAndSync {
            $0.edgeCustomColorArgb = argb
            $0.edgeColorTheme = .CUSTOM
            $0.edgeLightingEnabled = true
        }
    }

    public func setEdgeCustomColorArgb(_ argb: Int64) {
        persistAndSync {
            $0.edgeCustomColorArgb = argb
            $0.edgeColorTheme = .CUSTOM
            $0.edgeLightingEnabled = true
        }
    }

    public func setEdgeThickness(_ dp: Double) {
        persistAndSync { $0.edgeThicknessDp = min(max(dp, 2.0), 16.0) }
    }

    public func setEdgeOpacity(_ opacity: Double) {
        persistAndSync { $0.edgeOpacity = min(max(opacity, 0.20), 1.0) }
    }

    public func setEdgeSpeed(_ speed: Double) {
        persistAndSync { $0.edgeSpeed = min(max(speed, 0.30), 2.50) }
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
        if next {
            guard #available(macOS 14.2, *) else {
                bannerMessage = "Requires macOS 14.2 Sonoma or newer for driverless audio processing"
                return
            }
        }
        do {
            try audioEngine.setSystemLoopbackEnabled(next, config: config)
            isSystemLoopbackActive = audioEngine.isLoopbackRunning
            reconcileDisplayTimer()
            if next {
                setupGuideHighlightPermission = false
                bannerMessage = "Driverless CoreAudio Process Tap Active (Zero Mic • 64-bit vDSP)"
                refreshAudioProcesses()
            } else {
                bannerMessage = "System Audio DSP Stopped"
            }
        } catch {
            isSystemLoopbackActive = audioEngine.isLoopbackRunning
            setupGuideHighlightPermission = true
            showSetupGuideSheet = true
            bannerMessage = error.localizedDescription
        }
    }

    public func relaunchAppToApplyPermissions() {
        let bundleURL = Bundle.main.bundleURL
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: cfg) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                NSApp.terminate(nil)
            }
        }
    }

    public func openSetupGuide(highlightPermission: Bool = false) {
        setupGuideHighlightPermission = highlightPermission
        showSetupGuideSheet = true
    }

    public func completeOnboarding() {
        setupGuideHighlightPermission = false
        showSetupGuideSheet = false
        if !config.hasCompletedOnboarding {
            persistAndSync { $0.hasCompletedOnboarding = true }
        }
    }

    public func openSystemAudioCapturePrivacySettings() {
        if #available(macOS 14.2, *) {
            audioEngine.probeSystemAudioCapturePermissionEntry()
        }
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AudioCapture",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture",
            "x-apple.systempreferences:com.apple.preference.security"
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    if let settingsApp = NSRunningApplication.runningApplications(
                        withBundleIdentifier: "com.apple.systempreferences"
                    ).first {
                        if #available(macOS 14.0, *) {
                            settingsApp.activate()
                        } else {
                            settingsApp.activate(options: .activateIgnoringOtherApps)
                        }
                    }
                }
                return
            }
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
