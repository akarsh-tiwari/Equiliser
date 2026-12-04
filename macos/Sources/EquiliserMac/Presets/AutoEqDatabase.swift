import Foundation

/// Built-in fast-lookup AutoEQ Headphone Calibration database (Harman-target 10-band ISO curves).
/// Applied in series before the user's creative EQ so any headphone/earbud achieves studio-neutral response.
public enum AutoEqDatabase {

    public static let profiles: [AutoEqHeadphoneProfile] = [
        // Apple
        AutoEqHeadphoneProfile(id: "apple_airpods_pro_2", brand: "Apple", model: "AirPods Pro 2 (USB-C / Lightning)", category: "TWS", preampDb: -2.5, bandGainsDb: [1.8, 0.6, -1.4, -1.8, 0.2, 1.4, 2.2, 2.0, -1.2, 1.4]),
        AutoEqHeadphoneProfile(id: "apple_airpods_pro_1", brand: "Apple", model: "AirPods Pro (1st Gen)", category: "TWS", preampDb: -3.2, bandGainsDb: [3.2, 1.4, -1.2, -1.6, 0.5, 1.8, 2.6, 2.2, -1.6, 1.8]),
        AutoEqHeadphoneProfile(id: "apple_airpods_max", brand: "Apple", model: "AirPods Max", category: "Over-Ear", preampDb: -3.6, bandGainsDb: [2.2, 0.8, -1.6, -1.4, 0.6, 1.6, 3.2, 3.4, -0.8, 2.0]),
        AutoEqHeadphoneProfile(id: "apple_airpods_4", brand: "Apple", model: "AirPods 4 (ANC)", category: "TWS", preampDb: -3.0, bandGainsDb: [3.4, 1.6, -1.8, -1.2, 0.4, 1.2, 2.4, 2.1, -1.0, 1.5]),
        AutoEqHeadphoneProfile(id: "apple_earpods", brand: "Apple", model: "EarPods (USB-C / 3.5mm)", category: "In-Ear", preampDb: -4.2, bandGainsDb: [4.6, 2.4, -1.4, -2.0, 0.8, 1.6, 2.8, 2.2, -1.4, 2.4]),

        // Sony
        AutoEqHeadphoneProfile(id: "sony_wh1000xm5", brand: "Sony", model: "WH-1000XM5", category: "Over-Ear", preampDb: -4.5, bandGainsDb: [1.2, -1.8, -4.2, -3.4, 0.6, 2.2, 3.8, 3.4, -0.6, 2.6]),
        AutoEqHeadphoneProfile(id: "sony_wh1000xm4", brand: "Sony", model: "WH-1000XM4", category: "Over-Ear", preampDb: -5.2, bandGainsDb: [0.6, -2.6, -5.0, -3.8, 0.8, 2.4, 4.2, 3.6, -1.0, 2.8]),
        AutoEqHeadphoneProfile(id: "sony_wf1000xm5", brand: "Sony", model: "WF-1000XM5", category: "TWS", preampDb: -3.8, bandGainsDb: [1.8, -0.6, -2.8, -2.4, 0.5, 1.8, 3.2, 3.0, -1.2, 2.2]),
        AutoEqHeadphoneProfile(id: "sony_wf1000xm4", brand: "Sony", model: "WF-1000XM4", category: "TWS", preampDb: -4.0, bandGainsDb: [1.4, -1.2, -3.2, -2.6, 0.4, 1.6, 3.6, 3.4, -0.8, 2.4]),

        // Bose
        AutoEqHeadphoneProfile(id: "bose_qc_ultra", brand: "Bose", model: "QuietComfort Ultra Headphones", category: "Over-Ear", preampDb: -3.4, bandGainsDb: [1.0, -1.2, -2.8, -2.2, 0.4, 1.8, 2.8, 2.6, -1.2, 1.8]),
        AutoEqHeadphoneProfile(id: "bose_qc45", brand: "Bose", model: "QuietComfort 45", category: "Over-Ear", preampDb: -3.8, bandGainsDb: [2.4, 0.8, -1.8, -1.6, 0.2, 1.4, 2.4, -1.6, -2.4, 1.6]),
        AutoEqHeadphoneProfile(id: "bose_qc_earbuds_2", brand: "Bose", model: "QuietComfort Earbuds II", category: "TWS", preampDb: -3.6, bandGainsDb: [0.8, -1.4, -3.2, -2.6, 0.6, 2.0, 3.0, 2.4, -1.0, 1.8]),

        // Sennheiser
        AutoEqHeadphoneProfile(id: "sennheiser_hd600", brand: "Sennheiser", model: "HD 600", category: "Over-Ear", preampDb: -4.8, bandGainsDb: [5.2, 3.6, 0.4, -1.2, -0.6, 0.4, 0.2, -1.4, 0.8, 2.4]),
        AutoEqHeadphoneProfile(id: "sennheiser_hd650", brand: "Sennheiser", model: "HD 650 / HD 6XX", category: "Over-Ear", preampDb: -4.6, bandGainsDb: [5.0, 3.2, -0.4, -1.6, -0.4, 0.6, 1.2, 1.4, 1.6, 2.8]),
        AutoEqHeadphoneProfile(id: "sennheiser_hd560s", brand: "Sennheiser", model: "HD 560S", category: "Over-Ear", preampDb: -3.2, bandGainsDb: [3.4, 2.0, 0.2, -0.6, 0.0, 0.4, -0.8, -1.8, 0.4, 1.4]),
        AutoEqHeadphoneProfile(id: "sennheiser_momentum_4", brand: "Sennheiser", model: "Momentum 4 Wireless", category: "Over-Ear", preampDb: -4.2, bandGainsDb: [0.4, -2.0, -3.8, -2.6, 0.6, 2.0, 3.2, 2.8, -0.8, 2.0]),
        AutoEqHeadphoneProfile(id: "sennheiser_ie200", brand: "Sennheiser", model: "IE 200", category: "IEM", preampDb: -2.8, bandGainsDb: [2.4, 1.2, -1.0, -1.2, 0.4, 1.4, 2.2, 1.6, -2.0, 1.4]),

        // OnePlus / Nothing / Samsung / boAt
        AutoEqHeadphoneProfile(id: "oneplus_buds_pro_2", brand: "OnePlus", model: "Buds Pro 2", category: "TWS", preampDb: -4.0, bandGainsDb: [0.6, -1.6, -3.6, -2.8, 0.6, 2.0, 3.4, 2.8, -1.8, 1.6]),
        AutoEqHeadphoneProfile(id: "oneplus_buds_3", brand: "OnePlus", model: "Buds 3", category: "TWS", preampDb: -3.8, bandGainsDb: [0.8, -1.4, -3.2, -2.6, 0.8, 2.2, 3.2, 2.6, -1.4, 1.8]),
        AutoEqHeadphoneProfile(id: "samsung_buds2_pro", brand: "Samsung", model: "Galaxy Buds2 Pro", category: "TWS", preampDb: -2.6, bandGainsDb: [1.6, 0.4, -1.4, -1.6, 0.4, 1.4, 2.0, 1.2, -2.2, 1.2]),
        AutoEqHeadphoneProfile(id: "samsung_buds3_pro", brand: "Samsung", model: "Galaxy Buds3 Pro", category: "TWS", preampDb: -2.8, bandGainsDb: [1.2, 0.2, -1.8, -1.8, 0.4, 1.6, 2.4, 1.8, -1.6, 1.4]),
        AutoEqHeadphoneProfile(id: "nothing_ear_2", brand: "Nothing", model: "Ear (2) / Ear (a)", category: "TWS", preampDb: -3.4, bandGainsDb: [1.0, -1.0, -2.8, -2.4, 0.6, 2.0, 2.8, 2.2, -1.8, 1.6]),
        AutoEqHeadphoneProfile(id: "boat_nirvana_ion", brand: "boAt", model: "Nirvana Ion / Airdopes", category: "TWS", preampDb: -5.0, bandGainsDb: [-0.8, -2.8, -4.6, -3.6, 0.8, 2.6, 4.0, 3.4, -1.6, 2.2]),
        AutoEqHeadphoneProfile(id: "boat_rockerz_450", brand: "boAt", model: "Rockerz 450 / 550", category: "Over-Ear", preampDb: -5.4, bandGainsDb: [-1.0, -3.2, -5.0, -4.0, 1.0, 2.8, 4.2, 3.6, -1.2, 2.4]),

        // Studio & Chi-Fi IEMs
        AutoEqHeadphoneProfile(id: "beyerdynamic_dt770_80", brand: "Beyerdynamic", model: "DT 770 Pro (80 Ohm)", category: "Over-Ear", preampDb: -3.6, bandGainsDb: [2.8, 0.6, -1.4, 0.8, 1.4, 1.2, 1.8, -1.2, -3.6, -1.2]),
        AutoEqHeadphoneProfile(id: "beyerdynamic_dt990_250", brand: "Beyerdynamic", model: "DT 990 Pro (250 Ohm)", category: "Over-Ear", preampDb: -4.2, bandGainsDb: [4.0, 1.8, -1.6, -1.4, 0.8, 1.4, 2.0, -1.8, -4.4, -1.6]),
        AutoEqHeadphoneProfile(id: "ath_m50x", brand: "Audio-Technica", model: "ATH-M50x", category: "Over-Ear", preampDb: -3.4, bandGainsDb: [1.4, -0.8, -2.6, -1.8, 0.8, 1.4, 2.2, 1.6, -2.0, 1.2]),
        AutoEqHeadphoneProfile(id: "moondrop_chu_2", brand: "Moondrop", model: "Chu II", category: "IEM", preampDb: -2.2, bandGainsDb: [1.4, 0.4, -1.2, -1.0, 0.4, 1.2, 1.8, 1.2, -1.4, 1.0]),
        AutoEqHeadphoneProfile(id: "moondrop_blessing_3", brand: "Moondrop", model: "Blessing 3", category: "IEM", preampDb: -2.4, bandGainsDb: [2.2, 1.2, -0.4, -0.6, 0.2, 0.8, 1.2, 0.6, -1.2, 1.0]),
        AutoEqHeadphoneProfile(id: "kz_zs10_pro", brand: "KZ", model: "ZS10 Pro", category: "IEM", preampDb: -4.2, bandGainsDb: [1.2, -1.0, -2.6, -1.8, 1.2, 2.4, 1.6, -1.4, -3.4, 1.2]),
        AutoEqHeadphoneProfile(id: "beats_studio_pro", brand: "Beats", model: "Studio Pro", category: "Over-Ear", preampDb: -3.2, bandGainsDb: [1.8, 0.4, -1.8, -1.6, 0.6, 1.8, 2.8, 2.4, -0.8, 1.6]),
        AutoEqHeadphoneProfile(id: "jbl_tune_760nc", brand: "JBL", model: "Tune 760NC / 770NC", category: "Over-Ear", preampDb: -3.0, bandGainsDb: [1.4, -0.4, -2.0, -1.8, 0.4, 1.6, 2.4, 2.0, -1.2, 1.4])
    ]

    private static let byId: [String: AutoEqHeadphoneProfile] = {
        Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
    }()

    public static func profile(forId id: String?) -> AutoEqHeadphoneProfile? {
        guard let id = id, !id.isEmpty else { return nil }
        return byId[id]
    }

    public static func search(_ query: String) -> [AutoEqHeadphoneProfile] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return profiles }
        let tokens = trimmed.split(separator: " ").map(String.init)
        return profiles.filter { profile in
            let haystack = "\(profile.brand) \(profile.model) \(profile.category)".lowercased()
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }
}
