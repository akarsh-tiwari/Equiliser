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
    private var cancellables = Set<AnyCancellable>()
    private var autoCandidateId: String? = nil
    private var autoStreak: Int = 0
    private var autoLastSwitch: TimeInterval = 0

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

        engine.$spectrumLevels
            .receive(on: RunLoop.main)
            .sink { [weak self] levels in
                self?.evaluateAutoPreset(levels: levels)
            }
            .store(in: &cancellables)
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
        config.autoGenrePresetMode = false
        config.activePresetId = preset.id
        config.bands = preset.bands
        config.preampDb = preset.preampDb
        config.autoPreamp = preset.autoPreamp
        config.bassBoostPercent = preset.bassBoostPercent
        config.limiterEnabled = preset.limiterEnabled
        config.isModifiedFromPreset = false
        statusBanner = "Preset: \(preset.name)"
    }

    public func toggleAutoGenreMode() {
        config.autoGenrePresetMode.toggle()
        autoCandidateId = nil
        autoStreak = 0
        statusBanner = config.autoGenrePresetMode
            ? "Smart Auto Mode ON — adapts preset to song"
            : "Smart Auto Mode OFF"
    }

    private func evaluateAutoPreset(levels: [Float]) {
        guard config.dspEnabled, config.autoGenrePresetMode, config.callClarityMode != .alwaysOn, levels.count >= 16 else { return }
        let sub = (levels[0] + levels[1] + levels[2]) / 3.0
        let midBass = (levels[3] + levels[4] + levels[5]) / 3.0
        let vocal = (levels[6] + levels[7] + levels[8] + levels[9] + levels[10]) / 5.0
        let pres = (levels[11] + levels[12] + levels[13]) / 3.0
        let air = (levels[14] + levels[15]) / 2.0
        let total = sub + midBass + vocal + pres + air
        guard total > 0.12 else { return }

        let rSub = sub / total
        let rMid = midBass / total
        let rVoc = vocal / total
        let rPres = pres / total
        let rAir = air / total
        let rms = total / 5.0

        let detected: String
        if rVoc >= 0.44 && rSub < 0.14 && rAir < 0.13 {
            detected = "podcast_clear_speech"
        } else if rSub >= 0.34 && rSub > rAir * 1.75 {
            detected = "sub_bass_cannon_808"
        } else if (rSub + rMid) >= 0.45 && rAir >= 0.16 && rms >= 0.18 {
            detected = "punchy_club_edm"
        } else if rPres >= 0.24 && rMid >= 0.18 && rAir >= 0.14 {
            detected = "rock_metal_clarity"
        } else if rVoc >= 0.29 && rAir >= 0.19 && rSub < 0.18 {
            detected = "acoustic_ghazal_unplugged"
        } else if rms < 0.16 && (rSub + rMid) >= 0.42 && rAir < 0.13 {
            detected = "lofi_chill_fletcher"
        } else if rVoc >= 0.31 && (rSub + rMid) >= 0.30 {
            detected = "bollywood_hindi_vocals"
        } else {
            detected = "harman_over_ear_2018"
        }

        guard detected != config.activePresetId else {
            autoCandidateId = nil
            autoStreak = 0
            return
        }
        if detected == autoCandidateId {
            autoStreak += 1
        } else {
            autoCandidateId = detected
            autoStreak = 1
        }
        guard autoStreak >= 12 else { return }
        let now = Date().timeIntervalSince1970
        guard now - autoLastSwitch >= 4.5 else { return }
        guard let preset = SharedPresets.findById(detected) else { return }
        autoLastSwitch = now
        autoCandidateId = nil
        autoStreak = 0
        config.activePresetId = preset.id
        config.bands = preset.bands
        config.preampDb = preset.preampDb
        config.autoPreamp = preset.autoPreamp
        config.bassBoostPercent = preset.bassBoostPercent
        config.limiterEnabled = preset.limiterEnabled
        config.isModifiedFromPreset = false
        statusBanner = "Auto Preset: \(preset.name)"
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
