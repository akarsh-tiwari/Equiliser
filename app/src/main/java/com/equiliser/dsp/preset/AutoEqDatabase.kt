package com.equiliser.dsp.preset

import com.equiliser.dsp.model.AutoEqHeadphoneProfile

/**
 * Harman-target 10-band ISO headphone calibration profiles applied in series prior to user EQ.
 */
object AutoEqDatabase {

    val profiles: List<AutoEqHeadphoneProfile> = listOf(
        // Apple
        AutoEqHeadphoneProfile("apple_airpods_pro_2", "Apple", "AirPods Pro 2 (USB-C / Lightning)", "TWS", -2.5f, listOf(1.8f, 0.6f, -1.4f, -1.8f, 0.2f, 1.4f, 2.2f, 2.0f, -1.2f, 1.4f)),
        AutoEqHeadphoneProfile("apple_airpods_pro_1", "Apple", "AirPods Pro (1st Gen)", "TWS", -3.2f, listOf(3.2f, 1.4f, -1.2f, -1.6f, 0.5f, 1.8f, 2.6f, 2.2f, -1.6f, 1.8f)),
        AutoEqHeadphoneProfile("apple_airpods_max", "Apple", "AirPods Max", "Over-Ear", -3.6f, listOf(2.2f, 0.8f, -1.6f, -1.4f, 0.6f, 1.6f, 3.2f, 3.4f, -0.8f, 2.0f)),
        AutoEqHeadphoneProfile("apple_airpods_4", "Apple", "AirPods 4 (ANC)", "TWS", -3.0f, listOf(3.4f, 1.6f, -1.8f, -1.2f, 0.4f, 1.2f, 2.4f, 2.1f, -1.0f, 1.5f)),
        AutoEqHeadphoneProfile("apple_earpods", "Apple", "EarPods (USB-C / 3.5mm)", "In-Ear", -4.2f, listOf(4.6f, 2.4f, -1.4f, -2.0f, 0.8f, 1.6f, 2.8f, 2.2f, -1.4f, 2.4f)),

        // Sony
        AutoEqHeadphoneProfile("sony_wh1000xm5", "Sony", "WH-1000XM5", "Over-Ear", -4.5f, listOf(1.2f, -1.8f, -4.2f, -3.4f, 0.6f, 2.2f, 3.8f, 3.4f, -0.6f, 2.6f)),
        AutoEqHeadphoneProfile("sony_wh1000xm4", "Sony", "WH-1000XM4", "Over-Ear", -5.2f, listOf(0.6f, -2.6f, -5.0f, -3.8f, 0.8f, 2.4f, 4.2f, 3.6f, -1.0f, 2.8f)),
        AutoEqHeadphoneProfile("sony_wf1000xm5", "Sony", "WF-1000XM5", "TWS", -3.8f, listOf(1.8f, -0.6f, -2.8f, -2.4f, 0.5f, 1.8f, 3.2f, 3.0f, -1.2f, 2.2f)),
        AutoEqHeadphoneProfile("sony_wf1000xm4", "Sony", "WF-1000XM4", "TWS", -4.0f, listOf(1.4f, -1.2f, -3.2f, -2.6f, 0.4f, 1.6f, 3.6f, 3.4f, -0.8f, 2.4f)),

        // Bose
        AutoEqHeadphoneProfile("bose_qc_ultra", "Bose", "QuietComfort Ultra Headphones", "Over-Ear", -3.4f, listOf(1.0f, -1.2f, -2.8f, -2.2f, 0.4f, 1.8f, 2.8f, 2.6f, -1.2f, 1.8f)),
        AutoEqHeadphoneProfile("bose_qc45", "Bose", "QuietComfort 45", "Over-Ear", -3.8f, listOf(2.4f, 0.8f, -1.8f, -1.6f, 0.2f, 1.4f, 2.4f, -1.6f, -2.4f, 1.6f)),
        AutoEqHeadphoneProfile("bose_qc_earbuds_2", "Bose", "QuietComfort Earbuds II", "TWS", -3.6f, listOf(0.8f, -1.4f, -3.2f, -2.6f, 0.6f, 2.0f, 3.0f, 2.4f, -1.0f, 1.8f)),

        // Sennheiser
        AutoEqHeadphoneProfile("sennheiser_hd600", "Sennheiser", "HD 600", "Over-Ear", -4.8f, listOf(5.2f, 3.6f, 0.4f, -1.2f, -0.6f, 0.4f, 0.2f, -1.4f, 0.8f, 2.4f)),
        AutoEqHeadphoneProfile("sennheiser_hd650", "Sennheiser", "HD 650 / HD 6XX", "Over-Ear", -4.6f, listOf(5.0f, 3.2f, -0.4f, -1.6f, -0.4f, 0.6f, 1.2f, 1.4f, 1.6f, 2.8f)),
        AutoEqHeadphoneProfile("sennheiser_hd560s", "Sennheiser", "HD 560S", "Over-Ear", -3.2f, listOf(3.4f, 2.0f, 0.2f, -0.6f, 0.0f, 0.4f, -0.8f, -1.8f, 0.4f, 1.4f)),
        AutoEqHeadphoneProfile("sennheiser_momentum_4", "Sennheiser", "Momentum 4 Wireless", "Over-Ear", -4.2f, listOf(0.4f, -2.0f, -3.8f, -2.6f, 0.6f, 2.0f, 3.2f, 2.8f, -0.8f, 2.0f)),
        AutoEqHeadphoneProfile("sennheiser_ie200", "Sennheiser", "IE 200", "IEM", -2.8f, listOf(2.4f, 1.2f, -1.0f, -1.2f, 0.4f, 1.4f, 2.2f, 1.6f, -2.0f, 1.4f)),

        // OnePlus / Nothing / Samsung / boAt
        AutoEqHeadphoneProfile("oneplus_buds_pro_2", "OnePlus", "Buds Pro 2", "TWS", -4.0f, listOf(0.6f, -1.6f, -3.6f, -2.8f, 0.6f, 2.0f, 3.4f, 2.8f, -1.8f, 1.6f)),
        AutoEqHeadphoneProfile("oneplus_buds_3", "OnePlus", "Buds 3", "TWS", -3.8f, listOf(0.8f, -1.4f, -3.2f, -2.6f, 0.8f, 2.2f, 3.2f, 2.6f, -1.4f, 1.8f)),
        AutoEqHeadphoneProfile("samsung_buds2_pro", "Samsung", "Galaxy Buds2 Pro", "TWS", -2.6f, listOf(1.6f, 0.4f, -1.4f, -1.6f, 0.4f, 1.4f, 2.0f, 1.2f, -2.2f, 1.2f)),
        AutoEqHeadphoneProfile("samsung_buds3_pro", "Samsung", "Galaxy Buds3 Pro", "TWS", -2.8f, listOf(1.2f, 0.2f, -1.8f, -1.8f, 0.4f, 1.6f, 2.4f, 1.8f, -1.6f, 1.4f)),
        AutoEqHeadphoneProfile("nothing_ear_2", "Nothing", "Ear (2) / Ear (a)", "TWS", -3.4f, listOf(1.0f, -1.0f, -2.8f, -2.4f, 0.6f, 2.0f, 2.8f, 2.2f, -1.8f, 1.6f)),
        AutoEqHeadphoneProfile("boat_nirvana_ion", "boAt", "Nirvana Ion / Airdopes", "TWS", -5.0f, listOf(-0.8f, -2.8f, -4.6f, -3.6f, 0.8f, 2.6f, 4.0f, 3.4f, -1.6f, 2.2f)),
        AutoEqHeadphoneProfile("boat_rockerz_450", "boAt", "Rockerz 450 / 550", "Over-Ear", -5.4f, listOf(-1.0f, -3.2f, -5.0f, -4.0f, 1.0f, 2.8f, 4.2f, 3.6f, -1.2f, 2.4f)),

        // Studio & IEMs
        AutoEqHeadphoneProfile("beyerdynamic_dt770_80", "Beyerdynamic", "DT 770 Pro (80 Ohm)", "Over-Ear", -3.6f, listOf(2.8f, 0.6f, -1.4f, 0.8f, 1.4f, 1.2f, 1.8f, -1.2f, -3.6f, -1.2f)),
        AutoEqHeadphoneProfile("beyerdynamic_dt990_250", "Beyerdynamic", "DT 990 Pro (250 Ohm)", "Over-Ear", -4.2f, listOf(4.0f, 1.8f, -1.6f, -1.4f, 0.8f, 1.4f, 2.0f, -1.8f, -4.4f, -1.6f)),
        AutoEqHeadphoneProfile("ath_m50x", "Audio-Technica", "ATH-M50x", "Over-Ear", -3.4f, listOf(1.4f, -0.8f, -2.6f, -1.8f, 0.8f, 1.4f, 2.2f, 1.6f, -2.0f, 1.2f)),
        AutoEqHeadphoneProfile("moondrop_chu_2", "Moondrop", "Chu II", "IEM", -2.2f, listOf(1.4f, 0.4f, -1.2f, -1.0f, 0.4f, 1.2f, 1.8f, 1.2f, -1.4f, 1.0f)),
        AutoEqHeadphoneProfile("moondrop_blessing_3", "Moondrop", "Blessing 3", "IEM", -2.4f, listOf(2.2f, 1.2f, -0.4f, -0.6f, 0.2f, 0.8f, 1.2f, 0.6f, -1.2f, 1.0f)),
        AutoEqHeadphoneProfile("kz_zs10_pro", "KZ", "ZS10 Pro", "IEM", -4.2f, listOf(1.2f, -1.0f, -2.6f, -1.8f, 1.2f, 2.4f, 1.6f, -1.4f, -3.4f, 1.2f)),
        AutoEqHeadphoneProfile("beats_studio_pro", "Beats", "Studio Pro", "Over-Ear", -3.2f, listOf(1.8f, 0.4f, -1.8f, -1.6f, 0.6f, 1.8f, 2.8f, 2.4f, -0.8f, 1.6f)),
        AutoEqHeadphoneProfile("jbl_tune_760nc", "JBL", "Tune 760NC / 770NC", "Over-Ear", -3.0f, listOf(1.4f, -0.4f, -2.0f, -1.8f, 0.4f, 1.6f, 2.4f, 2.0f, -1.2f, 1.4f))
    )

    private val byId: Map<String, AutoEqHeadphoneProfile> by lazy {
        profiles.associateBy { it.id }
    }

    fun profileForId(id: String?): AutoEqHeadphoneProfile? {
        if (id.isNullOrBlank()) return null
        return byId[id]
    }

    fun search(query: String): List<AutoEqHeadphoneProfile> {
        val trimmed = query.trim().lowercase()
        if (trimmed.isEmpty()) return profiles
        val tokens = trimmed.split(Regex("\\s+")).filter { it.isNotEmpty() }
        return profiles.filter { profile ->
            val haystack = "${profile.brand} ${profile.model} ${profile.category}".lowercase()
            tokens.all { haystack.contains(it) }
        }
    }
}
