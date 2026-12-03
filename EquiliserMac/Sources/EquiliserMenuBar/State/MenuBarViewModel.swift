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
        var lin = [Float](repeating: 0, count: 16)
        var peak: Float = 0
        for i in 0..<16 {
            let v = min(max(levels[i], 0), 1)
            if v > peak { peak = v }
            lin[i] = max(0, powf(10.0, (v * 34.0) / 20.0) - 1.0) / 420.0
        }
        guard peak >= 0.06 else { return }

        let sub = sqrtf((lin[0] + lin[1] + lin[2]) / 3.0)
        let midBass = sqrtf((lin[3] + lin[4] + lin[5]) / 3.0)
        let vocal = sqrtf((lin[6] + lin[7] + lin[8] + lin[9] + lin[10]) / 5.0)
        let pres = sqrtf((lin[11] + lin[12] + lin[13]) / 3.0)
        let air = sqrtf((lin[14] + lin[15]) / 2.0)
        let total = sub + midBass + vocal + pres + air
        guard total > 0.005 else { return }

        let rSub = sub / total
        let rMid = midBass / total
        let rVoc = vocal / total
        let rPres = pres / total
        let rAir = air / total
        let rms = peak * 0.55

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
            let dS = (rSub - pS) * 2.4
            let dM = (rMid - pM) * 1.9
            let dV = (rVoc - pV) * 2.3
            let dP = (rPres - pP) * 2.1
            let dA = (rAir - pA) * 2.1
            let dL = (rms - pL) * 0.7
            let pen: Float = (pid == "harman_over_ear_2018") ? 0.0045 : 0.0
            let dist = dS * dS + dM * dM + dV * dV + dP * dP + dA * dA + dL * dL + pen
            if dist < bestDist {
                bestDist = dist
                detected = pid
            }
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
