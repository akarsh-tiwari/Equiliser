import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

@MainActor
public final class EquiliserStore: ObservableObject {

    @Published public private(set) var config: PersistedDspConfig
    @Published public private(set) var connectedOutput: ConnectedMacOutput = ConnectedMacOutput()
    @Published public private(set) var visualizerFrame: VisualizerFrame = VisualizerFrame()
    @Published public var selectedBandIndex: Int = 1
    @Published public var bannerMessage: String?
    @Published public private(set) var isPlayingReferenceFile: Bool = false
    @Published public private(set) var isSystemLoopbackActive: Bool = false
    @Published public private(set) var loadedTrackTitle: String?
    @Published public private(set) var availableDevices: [AudioDeviceDescriptor] = []

    private var audioEngine: CoreAudioSystemEngine!
    private var displayTimer: Timer?
    private let configFileURL: URL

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
        self.configFileURL = folder.appendingPathComponent("config_v2_2.json")

        if let data = try? Data(contentsOf: configFileURL),
           let decoded = try? JSONDecoder().decode(PersistedDspConfig.self, from: data) {
            self.config = Self.sanitized(decoded)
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

    /// Safari-like zero-idle-energy scheduler: runs 60fps UI timer ONLY when needed.
    private func reconcileDisplayTimer() {
        let needTimer = (config.visualizerEnabled || config.edgeLightingEnabled) &&
            (isPlayingReferenceFile || isSystemLoopbackActive)
        if needTimer {
            guard displayTimer == nil else { return }
            displayTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self else { return }
                    self.visualizerFrame = self.audioEngine.kernel.snapshotVisualizerFrame()
                }
            }
        } else {
            displayTimer?.invalidate()
            displayTimer = nil
            visualizerFrame = VisualizerFrame()
        }
    }

    private func handleOutputRouteChange(_ output: ConnectedMacOutput) {
        let previousProfile = connectedOutput.profile
        connectedOutput = output
        availableDevices = audioEngine.listAudioDevices()
        guard config.autoDeviceSwitch, previousProfile != output.profile else { return }
        let targetId = config.devicePresetMap[output.profile.rawValue] ?? output.profile.defaultPresetId
        selectPreset(targetId)
        bannerMessage = "Switched to '\(activePreset?.name ?? targetId)' for \(output.deviceName)"
    }

    // MARK: - User Actions

    public func setDspEnabled(_ enabled: Bool) {
        persistAndSync { $0.dspEnabled = enabled }
    }

    public func setKeepAliveInMenuBar(_ enabled: Bool) {
        persistAndSync { $0.permanentBackgroundMode = enabled }
        bannerMessage = enabled
            ? "Menu Bar Resident Mode ON (stays active after closing window)"
            : "Auto-Quit on Window Close ON • Zero background processes"
    }

    public func selectPreset(_ id: String) {
        let canonical = MacBuiltInPresets.resolveCanonicalId(id)
        guard let preset = MacBuiltInPresets.findById(canonical)
                ?? config.customPresets.first(where: { $0.id == canonical }) else { return }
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
            cfg.devicePresetMap[connectedOutput.profile.rawValue] = preset.id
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
        do {
            try audioEngine.setSystemLoopbackEnabled(next, config: config)
            isSystemLoopbackActive = audioEngine.isLoopbackRunning
            reconcileDisplayTimer()
            bannerMessage = next
                ? "CoreAudio Loopback Active (64-bit vDSP)"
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
