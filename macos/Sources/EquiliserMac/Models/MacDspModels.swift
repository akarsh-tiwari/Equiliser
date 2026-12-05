import Foundation

public enum DspConstants {
    public static let isoFrequencies: [Double] = [
        31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000
    ]
    public static let isoShortLabels: [String] = [
        "31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"
    ]
    public static let isoFullLabels: [String] = [
        "31 Hz", "62 Hz", "125 Hz", "250 Hz", "500 Hz",
        "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"
    ]

    public static let minBandGainDb: Double = -12.0
    public static let maxBandGainDb: Double = 12.0
    public static let minQFactor: Double = 0.50
    public static let maxQFactor: Double = 4.00
    public static let defaultQFactor: Double = 1.41

    public static let minPreampDb: Double = -15.0
    public static let maxPreampDb: Double = 15.0
    public static let limiterThresholdDbfs: Double = -0.1

    public static let visualizerBinCount: Int = 32
    public static let visualizerWavePoints: Int = 64
}

public enum EqStageMode: String, Codable, CaseIterable, Identifiable {
    case DUAL_PRE_POST
    case POST_EQ_ONLY
    case PRE_EQ_ONLY

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .DUAL_PRE_POST: return "Pre + Post Hybrid"
        case .POST_EQ_ONLY: return "Post-EQ Linear"
        case .PRE_EQ_ONLY: return "Pre-EQ Dynamic"
        }
    }

    public var subtitle: String {
        switch self {
        case .DUAL_PRE_POST:
            return "Sub-bass warmth + 64-bit vDSP precision before -0.1 dBFS brickwall limiter"
        case .POST_EQ_ONLY:
            return "100% phase-clean 64-bit vDSP biquad cascade"
        case .PRE_EQ_ONLY:
            return "Dynamic contour stage feeding soft-knee compressor & brickwall limiter"
        }
    }
}

public enum VisualizerStyle: String, Codable, CaseIterable, Identifiable {
    case CLASSIC_BARS
    case CIRCULAR_HALO
    case SUB_BASS_EARTHQUAKE
    case BEZIER_FLUID_WAVE
    case MIRROR_SYMMETRICAL
    case PARTICLE_STARBURST
    case RETRO_LED_VU
    case MINIMAL_VOCAL_LINE

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .CLASSIC_BARS: return "Classic Spectrum Bars"
        case .CIRCULAR_HALO: return "Circular Radial Halo"
        case .SUB_BASS_EARTHQUAKE: return "Sub-Bass Earthquake Wave"
        case .BEZIER_FLUID_WAVE: return "Smooth Bezier Fluid Wave"
        case .MIRROR_SYMMETRICAL: return "Mirror Symmetrical Bars"
        case .PARTICLE_STARBURST: return "Particle Starburst"
        case .RETRO_LED_VU: return "Retro LED VU Matrix"
        case .MINIMAL_VOCAL_LINE: return "Minimalist Vocal Line"
        }
    }

    public var shortLabel: String {
        switch self {
        case .CLASSIC_BARS: return "Bars"
        case .CIRCULAR_HALO: return "Radial Halo"
        case .SUB_BASS_EARTHQUAKE: return "Bass Quake"
        case .BEZIER_FLUID_WAVE: return "Fluid Silk"
        case .MIRROR_SYMMETRICAL: return "Mirror"
        case .PARTICLE_STARBURST: return "Starburst"
        case .RETRO_LED_VU: return "Retro LED"
        case .MINIMAL_VOCAL_LINE: return "Vocal Line"
        }
    }
}

public enum VisualizerPalette: String, Codable, CaseIterable, Identifiable {
    case MATCH_THEME
    case CYAN_EMERALD
    case NEON_PURPLE_PINK
    case FIRE_GOLD
    case ADAPTIVE_ACCENT

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .MATCH_THEME: return "Match Background Theme"
        case .CYAN_EMERALD: return "Safari Cyan / Mint"
        case .NEON_PURPLE_PINK: return "Ultraviolet / Rose"
        case .FIRE_GOLD: return "Solar Gold"
        case .ADAPTIVE_ACCENT: return "macOS Accent"
        }
    }
}

public enum AppBackgroundTheme: String, Codable, CaseIterable, Identifiable {
    case AMOLED_PITCH_BLACK
    case FROSTED_TRANSLUCENT_GLASS
    case MIDNIGHT_CYBERPUNK_NEON
    case WARM_STUDIO_AMBER
    case MINIMALIST_LIGHT_SILVER
    case CUSTOM_GRADIENT

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .AMOLED_PITCH_BLACK: return "Pure AMOLED Pitch Black"
        case .FROSTED_TRANSLUCENT_GLASS: return "Frosted macOS Translucent Glass"
        case .MIDNIGHT_CYBERPUNK_NEON: return "Midnight Cyberpunk Neon"
        case .WARM_STUDIO_AMBER: return "Warm Studio Amber / Vinyl"
        case .MINIMALIST_LIGHT_SILVER: return "Minimalist Light / Clean Silver"
        case .CUSTOM_GRADIENT: return "Custom Gradient & Solid"
        }
    }

    public var shortLabel: String {
        switch self {
        case .AMOLED_PITCH_BLACK: return "AMOLED #000"
        case .FROSTED_TRANSLUCENT_GLASS: return "Frosted Glass"
        case .MIDNIGHT_CYBERPUNK_NEON: return "Cyberpunk"
        case .WARM_STUDIO_AMBER: return "Studio Amber"
        case .MINIMALIST_LIGHT_SILVER: return "Clean Silver"
        case .CUSTOM_GRADIENT: return "Custom"
        }
    }

    public var subtitle: String {
        switch self {
        case .AMOLED_PITCH_BLACK: return "True #000000 zero-glow battery saver"
        case .FROSTED_TRANSLUCENT_GLASS: return "Native NSVisualEffectView glassmorphism"
        case .MIDNIGHT_CYBERPUNK_NEON: return "Deep neon magenta-cyan dark gradient"
        case .WARM_STUDIO_AMBER: return "Analog vacuum-tube gold & vinyl walnut"
        case .MINIMALIST_LIGHT_SILVER: return "Crisp Apple daylight studio silver"
        case .CUSTOM_GRADIENT: return "Custom gradient or solid background + accent"
        }
    }
}

public enum EdgeTriggerMode: String, Codable, CaseIterable, Identifiable {
    case FULL_SPECTRUM
    case BASS_ONLY
    case VOCALS_ONLY

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .FULL_SPECTRUM: return "Bass + Vocals"
        case .BASS_ONLY: return "Bass Only (20–150 Hz)"
        case .VOCALS_ONLY: return "Vocals Only (1–8 kHz)"
        }
    }
}

public enum EdgeColorTheme: String, Codable, CaseIterable, Identifiable {
    case ADAPTIVE_THEME
    case VOICE_FLOW_LINE
    case CYBER_CYAN
    case RGB_SPECTRUM
    case BASS_RED_GOLD
    case AMOLED_WHITE
    case CUSTOM

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ADAPTIVE_THEME: return "Match Theme"
        case .VOICE_FLOW_LINE: return "Voice Flow Runner (Dynamic)"
        case .CYBER_CYAN: return "Safari Cyan"
        case .RGB_SPECTRUM: return "Liquid Spectrum"
        case .BASS_RED_GOLD: return "Warm Amber-Crimson"
        case .AMOLED_WHITE: return "Starlight Silver"
        case .CUSTOM: return "Custom Color"
        }
    }
}

public enum MacOutputProfile: String, Codable, CaseIterable, Identifiable {
    case SPEAKER = "SPEAKER"
    case WIRED_HEADPHONES = "WIRED_HEADPHONES"
    case BLUETOOTH = "BLUETOOTH"
    case USB_DAC = "USB_DAC"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .SPEAKER: return "MacBook Air 4-Speaker Array"
        case .WIRED_HEADPHONES: return "3.5mm High-Impedance Jack"
        case .BLUETOOTH: return "AirPods / Bluetooth Audio"
        case .USB_DAC: return "USB-C / Thunderbolt DAC"
        }
    }

    public var defaultPresetId: String {
        switch self {
        case .SPEAKER: return "m4_air_speakers_master"
        case .WIRED_HEADPHONES: return "harman_over_ear_2018"
        case .BLUETOOTH: return "airpods_pro_2_adaptive"
        case .USB_DAC: return "crinacle_ief_sub"
        }
    }
}

public struct EqBandConfig: Codable, Equatable, Identifiable {
    public var index: Int
    public var frequencyHz: Double
    public var gainDb: Double
    public var qFactor: Double
    public var enabled: Bool

    public var id: Int { index }

    public init(
        index: Int,
        frequencyHz: Double,
        gainDb: Double = 0.0,
        qFactor: Double = DspConstants.defaultQFactor,
        enabled: Bool = true
    ) {
        self.index = index
        self.frequencyHz = frequencyHz
        self.gainDb = gainDb
        self.qFactor = qFactor
        self.enabled = enabled
    }

    public func clamped() -> EqBandConfig {
        let g = (min(max(gainDb, DspConstants.minBandGainDb), DspConstants.maxBandGainDb) * 10.0).rounded() / 10.0
        let q = (min(max(qFactor, DspConstants.minQFactor), DspConstants.maxQFactor) * 100.0).rounded() / 100.0
        return EqBandConfig(index: index, frequencyHz: frequencyHz, gainDb: g, qFactor: q, enabled: enabled)
    }
}

public struct EqPreset: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var subtitle: String
    public var category: String
    public var isBuiltIn: Bool
    public var bands: [EqBandConfig]
    public var preampDb: Double
    public var autoPreamp: Bool
    public var bassBoostPercent: Double
    public var virtualizerPercent: Double
    public var limiterEnabled: Bool
    public var stageMode: EqStageMode

    public init(
        id: String,
        name: String,
        subtitle: String,
        category: String,
        isBuiltIn: Bool,
        bands: [EqBandConfig],
        preampDb: Double = 0.0,
        autoPreamp: Bool = true,
        bassBoostPercent: Double = 0.0,
        virtualizerPercent: Double = 0.0,
        limiterEnabled: Bool = true,
        stageMode: EqStageMode = .DUAL_PRE_POST
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.category = category
        self.isBuiltIn = isBuiltIn
        self.bands = bands
        self.preampDb = preampDb
        self.autoPreamp = autoPreamp
        self.bassBoostPercent = bassBoostPercent
        self.virtualizerPercent = virtualizerPercent
        self.limiterEnabled = limiterEnabled
        self.stageMode = stageMode
    }
}

public struct ConnectedMacOutput: Equatable {
    public var profile: MacOutputProfile
    public var deviceName: String
    public var sampleRateHz: Double
    public var isVirtualLoopback: Bool

    public init(
        profile: MacOutputProfile = .SPEAKER,
        deviceName: String = "MacBook Air Speakers",
        sampleRateHz: Double = 48000.0,
        isVirtualLoopback: Bool = false
    ) {
        self.profile = profile
        self.deviceName = deviceName
        self.sampleRateHz = sampleRateHz
        self.isVirtualLoopback = isVirtualLoopback
    }
}

public struct VisualizerFrame: Equatable {
    public var spectrum: [Float]
    public var peakHold: [Float]
    public var waveform: [Float]
    public var subBassLevel: Float
    public var vocalMidLevel: Float
    public var highShimmerLevel: Float
    public var overallRms: Float
    public var isAudioActive: Bool
    public var phaseRad: Float

    public init(
        spectrum: [Float] = Array(repeating: 0, count: DspConstants.visualizerBinCount),
        peakHold: [Float] = Array(repeating: 0, count: DspConstants.visualizerBinCount),
        waveform: [Float] = Array(repeating: 0, count: DspConstants.visualizerWavePoints),
        subBassLevel: Float = 0,
        vocalMidLevel: Float = 0,
        highShimmerLevel: Float = 0,
        overallRms: Float = 0,
        isAudioActive: Bool = false,
        phaseRad: Float = 0
    ) {
        self.spectrum = spectrum
        self.peakHold = peakHold
        self.waveform = waveform
        self.subBassLevel = subBassLevel
        self.vocalMidLevel = vocalMidLevel
        self.highShimmerLevel = highShimmerLevel
        self.overallRms = overallRms
        self.isAudioActive = isAudioActive
        self.phaseRad = phaseRad
    }
}

public struct AutoEqHeadphoneProfile: Identifiable, Codable, Equatable {
    public let id: String
    public let brand: String
    public let model: String
    public let category: String
    public let preampDb: Double
    public let bandGainsDb: [Double]

    public var displayName: String { "\(brand) \(model)" }

    public init(
        id: String,
        brand: String,
        model: String,
        category: String,
        preampDb: Double = 0.0,
        bandGainsDb: [Double]
    ) {
        self.id = id
        self.brand = brand
        self.model = model
        self.category = category
        self.preampDb = preampDb
        self.bandGainsDb = bandGainsDb
    }
}

public struct AudioAppProcessInfo: Identifiable, Equatable {
    public let id: UInt32 // CoreAudio AudioObjectID
    public let pid: pid_t
    public let bundleId: String
    public let name: String
    public let isRunningOutput: Bool

    public init(
        id: UInt32,
        pid: pid_t,
        bundleId: String,
        name: String,
        isRunningOutput: Bool
    ) {
        self.id = id
        self.pid = pid
        self.bundleId = bundleId
        self.name = name
        self.isRunningOutput = isRunningOutput
    }
}

public struct PerAppAudioRule: Codable, Equatable, Identifiable {
    public var id: String { key }
    public var key: String // bundleId or process name
    public var displayName: String
    public var volumeMultiplier: Double // 0.0 ... 2.0 (0% - 200% boost)
    public var isMuted: Bool
    public var outputDeviceUID: String? // nil = follow system default output
    public var eqPresetId: String? // nil = follow global EQ
    public var bypassEq: Bool

    public init(
        key: String,
        displayName: String,
        volumeMultiplier: Double = 1.0,
        isMuted: Bool = false,
        outputDeviceUID: String? = nil,
        eqPresetId: String? = nil,
        bypassEq: Bool = false
    ) {
        self.key = key
        self.displayName = displayName
        self.volumeMultiplier = min(max(volumeMultiplier, 0.0), 2.0)
        self.isMuted = isMuted
        self.outputDeviceUID = outputDeviceUID
        self.eqPresetId = eqPresetId
        self.bypassEq = bypassEq
    }
}

public struct DeviceAudioMemory: Codable, Equatable {
    public var deviceKey: String
    public var activePresetId: String
    public var bands: [EqBandConfig]
    public var preampDb: Double
    public var autoPreamp: Bool
    public var bassBoostPercent: Double
    public var virtualizerPercent: Double
    public var autoEqProfileId: String?
    public var binaural3dEnabled: Bool
    public var binauralRoomSizePercent: Double
    public var binauralSurroundIntensityPercent: Double
    public var subBassPunchPercent: Double
    public var fidelityEnhancerPercent: Double
    public var nightModeEnabled: Bool
    public var orbit3dEnabled: Bool

    public init(
        deviceKey: String,
        activePresetId: String,
        bands: [EqBandConfig],
        preampDb: Double,
        autoPreamp: Bool,
        bassBoostPercent: Double,
        virtualizerPercent: Double = 0.0,
        autoEqProfileId: String? = nil,
        binaural3dEnabled: Bool = false,
        binauralRoomSizePercent: Double = 40.0,
        binauralSurroundIntensityPercent: Double = 60.0,
        subBassPunchPercent: Double = 0.0,
        fidelityEnhancerPercent: Double = 0.0,
        nightModeEnabled: Bool = false,
        orbit3dEnabled: Bool = false
    ) {
        self.deviceKey = deviceKey
        self.activePresetId = activePresetId
        self.bands = bands
        self.preampDb = preampDb
        self.autoPreamp = autoPreamp
        self.bassBoostPercent = bassBoostPercent
        self.virtualizerPercent = virtualizerPercent
        self.autoEqProfileId = autoEqProfileId
        self.binaural3dEnabled = binaural3dEnabled
        self.binauralRoomSizePercent = binauralRoomSizePercent
        self.binauralSurroundIntensityPercent = binauralSurroundIntensityPercent
        self.subBassPunchPercent = subBassPunchPercent
        self.fidelityEnhancerPercent = fidelityEnhancerPercent
        self.nightModeEnabled = nightModeEnabled
        self.orbit3dEnabled = orbit3dEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deviceKey = try c.decode(String.self, forKey: .deviceKey)
        activePresetId = try c.decode(String.self, forKey: .activePresetId)
        bands = try c.decode([EqBandConfig].self, forKey: .bands)
        preampDb = try c.decode(Double.self, forKey: .preampDb)
        autoPreamp = try c.decode(Bool.self, forKey: .autoPreamp)
        bassBoostPercent = try c.decode(Double.self, forKey: .bassBoostPercent)
        virtualizerPercent = try c.decodeIfPresent(Double.self, forKey: .virtualizerPercent) ?? 0.0
        autoEqProfileId = try c.decodeIfPresent(String.self, forKey: .autoEqProfileId)
        binaural3dEnabled = try c.decodeIfPresent(Bool.self, forKey: .binaural3dEnabled) ?? false
        binauralRoomSizePercent = try c.decodeIfPresent(Double.self, forKey: .binauralRoomSizePercent) ?? 40.0
        binauralSurroundIntensityPercent = try c.decodeIfPresent(Double.self, forKey: .binauralSurroundIntensityPercent) ?? 60.0
        subBassPunchPercent = try c.decodeIfPresent(Double.self, forKey: .subBassPunchPercent) ?? 0.0
        fidelityEnhancerPercent = try c.decodeIfPresent(Double.self, forKey: .fidelityEnhancerPercent) ?? 0.0
        nightModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .nightModeEnabled) ?? false
        orbit3dEnabled = try c.decodeIfPresent(Bool.self, forKey: .orbit3dEnabled) ?? false
    }
}

public struct GlobalHotkeyBindings: Codable, Equatable {
    public var enabled: Bool
    public var toggleBypass: String
    public var toggleSurround: String
    public var toggleNightMode: String
    public var cyclePreset: String

    public init(
        enabled: Bool = true,
        toggleBypass: String = "Cmd+Opt+E",
        toggleSurround: String = "Cmd+Opt+3",
        toggleNightMode: String = "Cmd+Opt+N",
        cyclePreset: String = "Cmd+Opt+P"
    ) {
        self.enabled = enabled
        self.toggleBypass = toggleBypass
        self.toggleSurround = toggleSurround
        self.toggleNightMode = toggleNightMode
        self.cyclePreset = cyclePreset
    }
}

public struct PersistedDspConfig: Codable, Equatable {
    public var dspEnabled: Bool
    public var attachGlobalMix: Bool
    public var activePresetId: String
    public var isModifiedFromPreset: Bool
    public var bands: [EqBandConfig]
    public var preampDb: Double
    public var autoPreamp: Bool
    public var bassBoostPercent: Double
    public var virtualizerPercent: Double
    public var orbit3dEnabled: Bool
    public var orbit3dSpeedHz: Double
    public var orbit3dDepthPercent: Double
    public var stereoBalance: Double
    public var limiterEnabled: Bool
    public var mbcEnabled: Bool
    public var stageMode: EqStageMode
    public var permanentBackgroundMode: Bool
    public var launchAtLogin: Bool
    public var stealthNotificationMode: Bool
    public var backgroundTheme: AppBackgroundTheme
    public var customBackgroundPrimaryArgb: Int64
    public var customBackgroundSecondaryArgb: Int64
    public var customBackgroundSolidOnly: Bool
    public var customThemeAccentArgb: Int64
    public var visualizerEnabled: Bool
    public var visualizerStyle: VisualizerStyle
    public var visualizerPalette: VisualizerPalette
    public var visualizerSensitivity: Double
    public var visualizerSmoothing: Double
    public var edgeLightingEnabled: Bool
    public var edgeOverlayOverOtherApps: Bool
    public var edgeTriggerMode: EdgeTriggerMode
    public var edgeThicknessDp: Double
    public var edgeGlowBlurDp: Double
    public var edgeOpacity: Double
    public var edgeSpeed: Double
    public var edgeColorTheme: EdgeColorTheme
    public var edgeCustomColorArgb: Int64
    public var autoDeviceSwitch: Bool
    public var autoGenrePresetMode: Bool
    public var devicePresetMap: [String: String]
    public var customPresets: [EqPreset]
    public var binaural3dEnabled: Bool
    public var binauralRoomSizePercent: Double
    public var binauralSurroundIntensityPercent: Double
    public var subBassPunchPercent: Double
    public var fidelityEnhancerPercent: Double
    public var nightModeEnabled: Bool
    public var autoEqProfileId: String?
    public var perAppRules: [String: PerAppAudioRule]
    public var deviceProfileMemory: [String: DeviceAudioMemory]
    public var globalHotkeys: GlobalHotkeyBindings
    public var hasCompletedOnboarding: Bool

    public static func defaultFlatBands() -> [EqBandConfig] {
        DspConstants.isoFrequencies.enumerated().map { idx, freq in
            EqBandConfig(index: idx, frequencyHz: freq, gainDb: 0.0, qFactor: DspConstants.defaultQFactor, enabled: true)
        }
    }

    public init(
        dspEnabled: Bool = true,
        attachGlobalMix: Bool = true,
        activePresetId: String = "m4_air_speakers_master",
        isModifiedFromPreset: Bool = false,
        bands: [EqBandConfig] = PersistedDspConfig.defaultFlatBands(),
        preampDb: Double = 0.0,
        autoPreamp: Bool = true,
        bassBoostPercent: Double = 10.0,
        virtualizerPercent: Double = 22.0,
        orbit3dEnabled: Bool = false,
        orbit3dSpeedHz: Double = 0.14,
        orbit3dDepthPercent: Double = 80.0,
        stereoBalance: Double = 0.0,
        limiterEnabled: Bool = true,
        mbcEnabled: Bool = true,
        stageMode: EqStageMode = .DUAL_PRE_POST,
        permanentBackgroundMode: Bool = true,
        launchAtLogin: Bool = false,
        stealthNotificationMode: Bool = true,
        backgroundTheme: AppBackgroundTheme = .FROSTED_TRANSLUCENT_GLASS,
        customBackgroundPrimaryArgb: Int64 = 0xFF0A101D,
        customBackgroundSecondaryArgb: Int64 = 0xFF1A0B2E,
        customBackgroundSolidOnly: Bool = false,
        customThemeAccentArgb: Int64 = 0xFF00E5FF,
        visualizerEnabled: Bool = true,
        visualizerStyle: VisualizerStyle = .BEZIER_FLUID_WAVE,
        visualizerPalette: VisualizerPalette = .MATCH_THEME,
        visualizerSensitivity: Double = 1.15,
        visualizerSmoothing: Double = 0.58,
        edgeLightingEnabled: Bool = false,
        edgeOverlayOverOtherApps: Bool = false,
        edgeTriggerMode: EdgeTriggerMode = .FULL_SPECTRUM,
        edgeThicknessDp: Double = 2.6,
        edgeGlowBlurDp: Double = 12.0,
        edgeOpacity: Double = 0.85,
        edgeSpeed: Double = 1.0,
        edgeColorTheme: EdgeColorTheme = .ADAPTIVE_THEME,
        edgeCustomColorArgb: Int64 = 0xFF00E5FF,
        autoDeviceSwitch: Bool = true,
        autoGenrePresetMode: Bool = false,
        devicePresetMap: [String: String] = [
            MacOutputProfile.SPEAKER.rawValue: MacOutputProfile.SPEAKER.defaultPresetId,
            MacOutputProfile.WIRED_HEADPHONES.rawValue: MacOutputProfile.WIRED_HEADPHONES.defaultPresetId,
            MacOutputProfile.BLUETOOTH.rawValue: MacOutputProfile.BLUETOOTH.defaultPresetId,
            MacOutputProfile.USB_DAC.rawValue: MacOutputProfile.USB_DAC.defaultPresetId
        ],
        customPresets: [EqPreset] = [],
        binaural3dEnabled: Bool = false,
        binauralRoomSizePercent: Double = 40.0,
        binauralSurroundIntensityPercent: Double = 60.0,
        subBassPunchPercent: Double = 0.0,
        fidelityEnhancerPercent: Double = 0.0,
        nightModeEnabled: Bool = false,
        autoEqProfileId: String? = nil,
        perAppRules: [String: PerAppAudioRule] = [:],
        deviceProfileMemory: [String: DeviceAudioMemory] = [:],
        globalHotkeys: GlobalHotkeyBindings = GlobalHotkeyBindings(),
        hasCompletedOnboarding: Bool = false
    ) {
        self.dspEnabled = dspEnabled
        self.attachGlobalMix = attachGlobalMix
        self.activePresetId = activePresetId
        self.isModifiedFromPreset = isModifiedFromPreset
        self.bands = bands
        self.preampDb = preampDb
        self.autoPreamp = autoPreamp
        self.bassBoostPercent = bassBoostPercent
        self.virtualizerPercent = virtualizerPercent
        self.orbit3dEnabled = orbit3dEnabled
        self.orbit3dSpeedHz = orbit3dSpeedHz
        self.orbit3dDepthPercent = orbit3dDepthPercent
        self.stereoBalance = stereoBalance
        self.limiterEnabled = limiterEnabled
        self.mbcEnabled = mbcEnabled
        self.stageMode = stageMode
        self.permanentBackgroundMode = permanentBackgroundMode
        self.launchAtLogin = launchAtLogin
        self.stealthNotificationMode = stealthNotificationMode
        self.backgroundTheme = backgroundTheme
        self.customBackgroundPrimaryArgb = customBackgroundPrimaryArgb
        self.customBackgroundSecondaryArgb = customBackgroundSecondaryArgb
        self.customBackgroundSolidOnly = customBackgroundSolidOnly
        self.customThemeAccentArgb = customThemeAccentArgb
        self.visualizerEnabled = visualizerEnabled
        self.visualizerStyle = visualizerStyle
        self.visualizerPalette = visualizerPalette
        self.visualizerSensitivity = visualizerSensitivity
        self.visualizerSmoothing = visualizerSmoothing
        self.edgeLightingEnabled = edgeLightingEnabled
        self.edgeOverlayOverOtherApps = edgeOverlayOverOtherApps
        self.edgeTriggerMode = edgeTriggerMode
        self.edgeThicknessDp = edgeThicknessDp
        self.edgeGlowBlurDp = edgeGlowBlurDp
        self.edgeOpacity = edgeOpacity
        self.edgeSpeed = edgeSpeed
        self.edgeColorTheme = edgeColorTheme
        self.edgeCustomColorArgb = edgeCustomColorArgb
        self.autoDeviceSwitch = autoDeviceSwitch
        self.autoGenrePresetMode = autoGenrePresetMode
        self.devicePresetMap = devicePresetMap
        self.customPresets = customPresets
        self.binaural3dEnabled = binaural3dEnabled
        self.binauralRoomSizePercent = binauralRoomSizePercent
        self.binauralSurroundIntensityPercent = binauralSurroundIntensityPercent
        self.subBassPunchPercent = subBassPunchPercent
        self.fidelityEnhancerPercent = fidelityEnhancerPercent
        self.nightModeEnabled = nightModeEnabled
        self.autoEqProfileId = autoEqProfileId
        self.perAppRules = perAppRules
        self.deviceProfileMemory = deviceProfileMemory
        self.globalHotkeys = globalHotkeys
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let def = PersistedDspConfig()
        dspEnabled = try c.decodeIfPresent(Bool.self, forKey: .dspEnabled) ?? def.dspEnabled
        attachGlobalMix = try c.decodeIfPresent(Bool.self, forKey: .attachGlobalMix) ?? def.attachGlobalMix
        activePresetId = try c.decodeIfPresent(String.self, forKey: .activePresetId) ?? def.activePresetId
        isModifiedFromPreset = try c.decodeIfPresent(Bool.self, forKey: .isModifiedFromPreset) ?? def.isModifiedFromPreset
        bands = try c.decodeIfPresent([EqBandConfig].self, forKey: .bands) ?? def.bands
        preampDb = try c.decodeIfPresent(Double.self, forKey: .preampDb) ?? def.preampDb
        autoPreamp = try c.decodeIfPresent(Bool.self, forKey: .autoPreamp) ?? def.autoPreamp
        bassBoostPercent = try c.decodeIfPresent(Double.self, forKey: .bassBoostPercent) ?? def.bassBoostPercent
        virtualizerPercent = try c.decodeIfPresent(Double.self, forKey: .virtualizerPercent) ?? def.virtualizerPercent
        orbit3dEnabled = try c.decodeIfPresent(Bool.self, forKey: .orbit3dEnabled) ?? false
        orbit3dSpeedHz = try c.decodeIfPresent(Double.self, forKey: .orbit3dSpeedHz) ?? 0.14
        orbit3dDepthPercent = try c.decodeIfPresent(Double.self, forKey: .orbit3dDepthPercent) ?? 80.0
        stereoBalance = try c.decodeIfPresent(Double.self, forKey: .stereoBalance) ?? 0.0
        limiterEnabled = try c.decodeIfPresent(Bool.self, forKey: .limiterEnabled) ?? def.limiterEnabled
        mbcEnabled = try c.decodeIfPresent(Bool.self, forKey: .mbcEnabled) ?? def.mbcEnabled
        stageMode = try c.decodeIfPresent(EqStageMode.self, forKey: .stageMode) ?? def.stageMode
        permanentBackgroundMode = try c.decodeIfPresent(Bool.self, forKey: .permanentBackgroundMode) ?? true
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        stealthNotificationMode = try c.decodeIfPresent(Bool.self, forKey: .stealthNotificationMode) ?? true
        backgroundTheme = try c.decodeIfPresent(AppBackgroundTheme.self, forKey: .backgroundTheme) ?? def.backgroundTheme
        customBackgroundPrimaryArgb = try c.decodeIfPresent(Int64.self, forKey: .customBackgroundPrimaryArgb) ?? def.customBackgroundPrimaryArgb
        customBackgroundSecondaryArgb = try c.decodeIfPresent(Int64.self, forKey: .customBackgroundSecondaryArgb) ?? def.customBackgroundSecondaryArgb
        customBackgroundSolidOnly = try c.decodeIfPresent(Bool.self, forKey: .customBackgroundSolidOnly) ?? def.customBackgroundSolidOnly
        customThemeAccentArgb = try c.decodeIfPresent(Int64.self, forKey: .customThemeAccentArgb) ?? def.customThemeAccentArgb
        visualizerEnabled = try c.decodeIfPresent(Bool.self, forKey: .visualizerEnabled) ?? def.visualizerEnabled
        visualizerStyle = try c.decodeIfPresent(VisualizerStyle.self, forKey: .visualizerStyle) ?? def.visualizerStyle
        visualizerPalette = try c.decodeIfPresent(VisualizerPalette.self, forKey: .visualizerPalette) ?? def.visualizerPalette
        visualizerSensitivity = try c.decodeIfPresent(Double.self, forKey: .visualizerSensitivity) ?? def.visualizerSensitivity
        visualizerSmoothing = try c.decodeIfPresent(Double.self, forKey: .visualizerSmoothing) ?? def.visualizerSmoothing
        edgeLightingEnabled = try c.decodeIfPresent(Bool.self, forKey: .edgeLightingEnabled) ?? false
        edgeOverlayOverOtherApps = try c.decodeIfPresent(Bool.self, forKey: .edgeOverlayOverOtherApps) ?? false
        edgeTriggerMode = try c.decodeIfPresent(EdgeTriggerMode.self, forKey: .edgeTriggerMode) ?? def.edgeTriggerMode
        edgeThicknessDp = try c.decodeIfPresent(Double.self, forKey: .edgeThicknessDp) ?? def.edgeThicknessDp
        edgeGlowBlurDp = try c.decodeIfPresent(Double.self, forKey: .edgeGlowBlurDp) ?? def.edgeGlowBlurDp
        edgeOpacity = try c.decodeIfPresent(Double.self, forKey: .edgeOpacity) ?? def.edgeOpacity
        edgeSpeed = try c.decodeIfPresent(Double.self, forKey: .edgeSpeed) ?? def.edgeSpeed
        edgeColorTheme = try c.decodeIfPresent(EdgeColorTheme.self, forKey: .edgeColorTheme) ?? def.edgeColorTheme
        edgeCustomColorArgb = try c.decodeIfPresent(Int64.self, forKey: .edgeCustomColorArgb) ?? def.edgeCustomColorArgb
        autoDeviceSwitch = try c.decodeIfPresent(Bool.self, forKey: .autoDeviceSwitch) ?? def.autoDeviceSwitch
        autoGenrePresetMode = try c.decodeIfPresent(Bool.self, forKey: .autoGenrePresetMode) ?? false
        devicePresetMap = try c.decodeIfPresent([String: String].self, forKey: .devicePresetMap) ?? def.devicePresetMap
        customPresets = try c.decodeIfPresent([EqPreset].self, forKey: .customPresets) ?? []
        binaural3dEnabled = try c.decodeIfPresent(Bool.self, forKey: .binaural3dEnabled) ?? false
        binauralRoomSizePercent = try c.decodeIfPresent(Double.self, forKey: .binauralRoomSizePercent) ?? 40.0
        binauralSurroundIntensityPercent = try c.decodeIfPresent(Double.self, forKey: .binauralSurroundIntensityPercent) ?? 60.0
        subBassPunchPercent = try c.decodeIfPresent(Double.self, forKey: .subBassPunchPercent) ?? 0.0
        fidelityEnhancerPercent = try c.decodeIfPresent(Double.self, forKey: .fidelityEnhancerPercent) ?? 0.0
        nightModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .nightModeEnabled) ?? false
        autoEqProfileId = try c.decodeIfPresent(String.self, forKey: .autoEqProfileId)
        perAppRules = try c.decodeIfPresent([String: PerAppAudioRule].self, forKey: .perAppRules) ?? [:]
        deviceProfileMemory = try c.decodeIfPresent([String: DeviceAudioMemory].self, forKey: .deviceProfileMemory) ?? [:]
        globalHotkeys = try c.decodeIfPresent(GlobalHotkeyBindings.self, forKey: .globalHotkeys) ?? GlobalHotkeyBindings()
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
    }
}

public struct EquiliserBackupPayload: Codable {
    public var version: Int
    public var exportedAtEpochMs: Int64
    public var activePresetId: String
    public var autoDeviceSwitch: Bool
    public var autoGenrePresetMode: Bool?
    public var devicePresetMap: [String: String]
    public var customPresets: [EqPreset]
    public var currentConfig: PersistedDspConfig?

    public init(
        version: Int = 3,
        exportedAtEpochMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        activePresetId: String,
        autoDeviceSwitch: Bool,
        autoGenrePresetMode: Bool? = false,
        devicePresetMap: [String: String],
        customPresets: [EqPreset],
        currentConfig: PersistedDspConfig?
    ) {
        self.version = version
        self.exportedAtEpochMs = exportedAtEpochMs
        self.activePresetId = activePresetId
        self.autoDeviceSwitch = autoDeviceSwitch
        self.autoGenrePresetMode = autoGenrePresetMode
        self.devicePresetMap = devicePresetMap
        self.customPresets = customPresets
        self.currentConfig = currentConfig
    }
}
