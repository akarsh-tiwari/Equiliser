import Foundation
import SwiftUI

public enum MenuBarDspConstants {
    public static let isoFrequencies: [Double] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    public static let isoShortLabels: [String] = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    public static let minGainDb: Double = -12.0
    public static let maxGainDb: Double = 12.0
    public static let minQ: Double = 0.5
    public static let maxQ: Double = 4.0
    public static let defaultQ: Double = 1.41
}

public enum MenuBarTheme: String, Codable, CaseIterable, Identifiable {
    case amoledPitchBlack = "AMOLED_PITCH_BLACK"
    case frostedTranslucentGlass = "FROSTED_TRANSLUCENT_GLASS"
    case midnightCyberpunkNeon = "MIDNIGHT_CYBERPUNK_NEON"
    case warmStudioAmber = "WARM_STUDIO_AMBER"
    case minimalistLightSilver = "MINIMALIST_LIGHT_SILVER"
    case customGradient = "CUSTOM_GRADIENT"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .amoledPitchBlack: return "AMOLED Black"
        case .frostedTranslucentGlass: return "Frosted Glass"
        case .midnightCyberpunkNeon: return "Cyberpunk"
        case .warmStudioAmber: return "Studio Amber"
        case .minimalistLightSilver: return "Clean Silver"
        case .customGradient: return "Custom"
        }
    }

    public var accentPrimary: Color {
        switch self {
        case .amoledPitchBlack: return Color(red: 0.0, green: 0.90, blue: 1.0)
        case .frostedTranslucentGlass: return Color(red: 0.22, green: 0.83, blue: 1.0)
        case .midnightCyberpunkNeon: return Color(red: 1.0, green: 0.18, blue: 0.58)
        case .warmStudioAmber: return Color(red: 1.0, green: 0.70, blue: 0.0)
        case .minimalistLightSilver: return Color(red: 0.0, green: 0.40, blue: 0.90)
        case .customGradient: return Color(red: 0.0, green: 0.90, blue: 1.0)
        }
    }

    public var accentSecondary: Color {
        switch self {
        case .amoledPitchBlack: return Color(red: 0.0, green: 0.90, blue: 0.46)
        case .frostedTranslucentGlass: return Color(red: 0.36, green: 0.90, blue: 0.69)
        case .midnightCyberpunkNeon: return Color(red: 0.0, green: 0.94, blue: 1.0)
        case .warmStudioAmber: return Color(red: 1.0, green: 0.43, blue: 0.25)
        case .minimalistLightSilver: return Color(red: 0.0, green: 0.60, blue: 0.41)
        case .customGradient: return Color(red: 0.0, green: 0.90, blue: 0.46)
        }
    }

    public var surfaceTint: Color {
        switch self {
        case .amoledPitchBlack: return Color.black.opacity(0.95)
        case .frostedTranslucentGlass: return Color(red: 0.07, green: 0.11, blue: 0.18).opacity(0.42)
        case .midnightCyberpunkNeon: return Color(red: 0.08, green: 0.04, blue: 0.16).opacity(0.86)
        case .warmStudioAmber: return Color(red: 0.10, green: 0.07, blue: 0.04).opacity(0.90)
        case .minimalistLightSilver: return Color(red: 0.95, green: 0.97, blue: 0.99).opacity(0.88)
        case .customGradient: return Color(red: 0.06, green: 0.09, blue: 0.15).opacity(0.88)
        }
    }

    public var isLight: Bool {
        self == .minimalistLightSilver
    }
}

public enum CallClarityMode: String, Codable, CaseIterable, Identifiable {
    case off = "OFF"
    case autoVoip = "AUTO_VOIP"
    case alwaysOn = "ALWAYS_ON"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .off: return "Music Mode"
        case .autoVoip: return "Auto Call Clarity"
        case .alwaysOn: return "Voice Boost On"
        }
    }
}

public struct MenuBarBand: Codable, Hashable, Identifiable {
    public let index: Int
    public let frequencyHz: Double
    public var gainDb: Double
    public var qFactor: Double
    public var enabled: Bool

    public var id: Int { index }

    public init(index: Int, frequencyHz: Double, gainDb: Double = 0.0, qFactor: Double = MenuBarDspConstants.defaultQ, enabled: Bool = true) {
        self.index = index
        self.frequencyHz = frequencyHz
        self.gainDb = gainDb
        self.qFactor = qFactor
        self.enabled = enabled
    }
}

public struct MenuBarPreset: Codable, Hashable, Identifiable {
    public let id: String
    public var name: String
    public var subtitle: String
    public var category: String
    public var isBuiltIn: Bool
    public var bands: [MenuBarBand]
    public var preampDb: Double
    public var autoPreamp: Bool
    public var bassBoostPercent: Double
    public var virtualizerPercent: Double
    public var limiterEnabled: Bool
    public var stageMode: String
}

public struct MenuBarConfig: Codable, Hashable {
    public var dspEnabled: Bool = true
    public var activePresetId: String = "m4_air_speakers_master"
    public var isModifiedFromPreset: Bool = false
    public var bands: [MenuBarBand] = MenuBarConfig.flatBands()
    public var preampDb: Double = 0.0
    public var autoPreamp: Bool = true
    public var bassBoostPercent: Double = 10.0
    public var limiterEnabled: Bool = true
    public var callClarityMode: CallClarityMode = .off
    public var autoGenrePresetMode: Bool = false
    public var orbit3dEnabled: Bool = false
    public var orbit3dSpeedHz: Double = 0.14
    public var orbit3dDepthPercent: Double = 80.0
    public var theme: MenuBarTheme = .amoledPitchBlack
    public var customPresets: [MenuBarPreset] = []

    public static func flatBands() -> [MenuBarBand] {
        MenuBarDspConstants.isoFrequencies.enumerated().map { idx, hz in
            MenuBarBand(index: idx, frequencyHz: hz, gainDb: 0.0, qFactor: MenuBarDspConstants.defaultQ, enabled: true)
        }
    }

    public func effectivePreampDb() -> Double {
        if !autoPreamp { return preampDb }
        let maxBandBoost = bands.filter(\.enabled).map(\.gainDb).filter { $0 > 0 }.max() ?? 0.0
        let bassDb = (bassBoostPercent / 100.0) * 7.5
        let headroom = -(max(maxBandBoost, bassDb))
        return max(-15.0, min(15.0, preampDb + headroom))
    }
}

public struct CrossPlatformBackupPayload: Codable {
    public var version: Int = 4
    public var exportedAtEpochMs: Int64
    public var activePresetId: String
    public var autoDeviceSwitch: Bool
    public var customPresets: [MenuBarPreset]
}
