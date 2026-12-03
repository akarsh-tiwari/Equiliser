import AppKit
import Combine
import Foundation
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
public final class MenuBarViewModel: ObservableObject {
    @Published public var config: MenuBarConfig {
        didSet {
            persistConfig()
            dspEngine.applyConfig(config)
        }
    }

    @Published public var launchAtLogin: Bool = false
    @Published public var statusBanner: String? = nil

    public let dspEngine: M4AudioDspEngine
    private let defaultsKey = "com.equiliser.pro.menubar.config.v1"

    public init() {
        let engine = M4AudioDspEngine()
        self.dspEngine = engine

        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(MenuBarConfig.self, from: data) {
            self.config = decoded
        } else {
            var initial = MenuBarConfig()
            if let m4 = SharedPresets.findById("m4_air_speakers_master") {
                initial.activePresetId = m4.id
                initial.bands = m4.bands
                initial.bassBoostPercent = m4.bassBoostPercent
                initial.preampDb = m4.preampDb
            }
            self.config = initial
        }

        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)
        engine.applyConfig(config)
    }

    public var allPresets: [MenuBarPreset] {
        SharedPresets.all + config.customPresets
    }

    public var activePreset: MenuBarPreset? {
        allPresets.first { $0.id == config.activePresetId }
    }

    public func setPopoverVisible(_ visible: Bool) {
        dspEngine.refreshDefaultOutputDeviceName()
        dspEngine.setPopoverVisible(visible, dspEnabled: config.dspEnabled)
    }

    public func selectPreset(id: String) {
        guard let preset = allPresets.first(where: { $0.id == id }) else { return }
        config.activePresetId = preset.id
        config.bands = preset.bands
        config.preampDb = preset.preampDb
        config.autoPreamp = preset.autoPreamp
        config.bassBoostPercent = preset.bassBoostPercent
        config.limiterEnabled = preset.limiterEnabled
        config.isModifiedFromPreset = false
        statusBanner = "Preset: \(preset.name)"
    }

    public func updateBandGain(index: Int, gainDb: Double) {
        guard index >= 0 && index < config.bands.count else { return }
        let clamped = max(MenuBarDspConstants.minGainDb, min(MenuBarDspConstants.maxGainDb, gainDb))
        config.bands[index].gainDb = (clamped * 10).rounded() / 10.0
        config.isModifiedFromPreset = true
    }

    public func resetFlat() {
        config.bands = MenuBarConfig.flatBands()
        config.preampDb = 0.0
        config.bassBoostPercent = 0.0
        config.activePresetId = "studio_flat"
        config.isModifiedFromPreset = false
        statusBanner = "Reset all 10 bands to 0.0 dB flat"
    }

    public func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            statusBanner = launchAtLogin ? "Launch at Login enabled" : "Launch at Login disabled"
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            statusBanner = "Login item requires .app bundle in /Applications"
        }
    }

    public func exportJsonPresetBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "equiliser_presets_backup.json"
        if panel.runModal() == .OK, let url = panel.url {
            let payload = CrossPlatformBackupPayload(
                version: 4,
                exportedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000),
                activePresetId: config.activePresetId,
                autoDeviceSwitch: true,
                customPresets: config.customPresets
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let encoded = try? encoder.encode(payload) {
                try? encoded.write(to: url)
                statusBanner = "Exported JSON backup"
            }
        }
    }

    public func importJsonPresetBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url,
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(CrossPlatformBackupPayload.self, from: data) {
            let existing = Set(config.customPresets.map(\.id))
            let added = decoded.customPresets.filter { !existing.contains($0.id) }
            config.customPresets.append(contentsOf: added)
            statusBanner = "Imported \(added.count) custom preset(s)"
        }
    }

    private func persistConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
