import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case english = "en"
    case hindi = "hi"

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .english: return "English"
        case .hindi: return "हिंदी (Hindi)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .english: return "EN"
        case .hindi: return "हिंदी"
        }
    }
}

/// Complete instant in-app English (`en`) & Hindi (`hi`) localization catalog for Equiliser Pro — Version 3.
public enum MacL10n {

    private static let enTable: [String: String] = [
        // App & Version
        "app_title": "EQUILISER PRO",
        "version_label": "Version 3",
        "about_subtitle": "Equiliser Pro for macOS • Version 3 • 64-Bit Apple Silicon vDSP",
        "status_dsp_on": "M-SERIES vDSP ACTIVE",
        "status_bypassed": "BYPASSED",
        "status_app_nap": "IDLE 0.0% CPU",
        "status_auto_suspend": "15m IDLE SUSPENDED",
        "status_live_stream": "LIVE STREAM",
        "status_call_clarity": "CALL CLARITY ON",
        "status_karaoke": "KARAOKE ON",
        "status_bt_auto": "BT AUTO-PRESET",
        "status_per_app": "PER-APP EQ",
        "status_boost_active": "VOLUME BOOST",

        // Header & Top Tabs
        "auto_route": "Auto-Route",
        "system_dsp_on": "System DSP ON",
        "start_system_dsp": "Start System DSP",
        "stop_system_dsp": "Stop System DSP",
        "quick_guide": "? Quick Guide",
        "dsp_on": "DSP ON",
        "dsp_off": "Bypassed",
        "tab_all": "Full Studio",
        "tab_eq": "EQ & Quick",
        "tab_headphones": "50 AutoEQ & BT",
        "tab_apps": "Per-App & Calls",
        "tab_tools": "Karaoke, Boost & Community",

        // Sidebar & Presets
        "sidebar_presets_title": "Audiophile Presets",
        "save_custom_preset": "Save Custom Preset",
        "edit_custom_preset": "Edit Custom Preset",
        "preset_name_placeholder": "Preset Name",
        "preset_subtitle_placeholder": "Notes / Subtitle",
        "search_presets_hint": "Search Bollywood, Rock, Pop, EDM, Gaming, Podcast…",
        "smart_auto_title": "Smart Auto Mode (150ms Crossfade)",
        "smart_auto_sub": "Adapts EQ to active app, song genre & output route",
        "btn_import_eqpro": "Import .eqpro / AutoEQ",
        "btn_export_eqpro": "Share .eqpro",
        "btn_backup_json": "Full JSON Backup",
        "btn_restore_json": "Restore JSON Backup",
        "btn_community_hub": "Community Presets Hub",
        "btn_save": "Save",
        "btn_update": "Update Curve & Name",
        "btn_cancel": "Cancel",
        "btn_delete": "Delete",
        "btn_close": "Close",
        "btn_got_it": "Got It",

        // Quick Controls & Sleep Timer (Home View)
        "header_quick_controls": "QUICK BASS BOOST, PREAMP GAIN & SLEEP TIMER",
        "bass_boost": "Bass Boost",
        "bass_boost_sub": "< 90 Hz sub-bass shelf + punch",
        "preamp_gain": "Preamp Gain",
        "auto_preamp_short": "Auto Headroom",
        "sleep_timer": "Sleep Timer",
        "sleep_off": "Off",
        "sleep_fading": "15s Smooth Fade-Out…",
        "sleep_custom_min": "Custom min",
        "sleep_start": "Start",
        "sleep_extend_5m": "+5m",
        "sleep_cancel": "Cancel",

        // Frequency Response & 10-Band EQ
        "header_freq_response": "64-BIT vDSP SPLINE FREQUENCY RESPONSE (150ms CROSSFADE)",
        "header_10_band": "10-BAND PARAMETRIC EQUALIZER (31 Hz – 16 kHz)",
        "btn_reset_flat": "Reset Flat",
        "limiter_safe": "-0.1 dBFS SAFE",
        "clip_risk": "CLIP RISK",
        "headroom_ok": "HEADROOM OK",

        // Themes & Visualizer
        "header_themes": "BACKGROUND THEMES & ADAPTIVE ACCENTS",
        "header_visualizer": "PROMOTION 8-MODE LIVE SPECTRUM & HI-RES ENGINE",
        "open_audio_file": "Open FLAC / ALAC / MP3",

        // Karaoke, Volume Booster, Spatial & Dynamics
        "header_dynamics_spatial": "DYNAMICS, KARAOKE VOCAL REMOVER & SAFE VOLUME BOOSTER",
        "karaoke_title": "Karaoke / Vocal Remover (300 Hz – 3.5 kHz Mid Cut)",
        "karaoke_sub": "Attenuates center-panned lead vocals while preserving stereo instruments & sub-bass",
        "karaoke_depth": "Vocal Attenuation Depth",
        "volume_booster_title": "Volume Booster (100% – 200%)",
        "volume_booster_sub": "Clean post-EQ gain boost protected by 64-sample -0.1 dBFS Safe Limiter",
        "volume_warning_title": "High Volume Booster Safety Warning",
        "volume_warning_body": "Boosting output above 100% increases loudness beyond standard macOS reference levels. Prolonged listening at high volume may damage hearing or cause small laptop speakers to distort. Equiliser Pro automatically keeps the -0.1 dBFS Safe Brickwall Limiter active for protection.",
        "volume_warning_accept": "I Understand — Enable Safe Boost",

        // Menu Bar, Idle Auto-Suspend & Lifecycle
        "header_menubar_lifecycle": "MENU BAR PERSISTENCE, 15m IDLE SUSPEND & EDGE GLOW",
        "keep_in_menubar": "Run in Menu Bar When Window Closes (Hide Dock Icon)",
        "launch_at_login": "Launch at Login (SMAppService)",
        "idle_suspend_title": "Smart Idle Auto-Suspend (15 min Silence Battery Saver)",
        "idle_suspend_sub": "Suspends CoreAudio DSP after 15 minutes of silence (0.0% CPU) and resumes instantly on audio",

        // 50 AutoEQ & Bluetooth Auto-Preset
        "header_autoeq": "50 AUTOEQ HEADPHONE PROFILES & BLUETOOTH AUTO-PRESET",
        "search_autoeq_hint": "Search Sony XM5, AirPods Pro 2/3, Buds2 Pro, Momentum 4, boAt, Nothing…",
        "bt_auto_toggle": "Bluetooth Auto-Preset (Auto-Apply on Connect & Revert on Disconnect)",
        "bt_bind_current": "Bind Current Preset & AutoEQ to Connected Bluetooth Device",
        "bt_linked_devices": "Linked Bluetooth Headphones",

        // Per-App EQ & Auto Call Clarity
        "header_per_app": "PER-APP EQ PROFILES, MIXER & AUTO CALL CLARITY",
        "call_clarity_title": "Auto Call Clarity (Zoom, FaceTime, Meet, Teams)",
        "call_clarity_sub": "Detects active call/mic sessions, boosts 1–4 kHz speech clarity & restores music preset after call",
        "per_app_quick_bind": "Quick App Preset Bindings (Spotify, Apple Music, Safari, Chrome, VLC, Zoom, FaceTime)",

        // Community Presets & Share/Backup
        "header_community": "COMMUNITY PRESETS HUB & .EQPRO SHARE / BACKUP",
        "community_refresh": "Refresh Feed",
        "community_apply": "Apply",
        "community_save": "Save Custom",
        "community_submit": "Copy Submission JSON",
        "share_code_placeholder": "Paste eqpro:// link, EQPRO1: code, or AutoEQ GraphicEQ…",
        "btn_import_code": "Import Code",
        "btn_copy_eqpro_link": "Copy .eqpro Share Link",

        // Language, About, Onboarding, What's New & Rating
        "header_about": "LANGUAGE (EN / हिंदी) & ABOUT EQUILISER PRO",
        "app_language": "App Language / ऐप की भाषा",
        "btn_whats_new": "What's New in Version 3",
        "btn_onboarding": "3-Step Setup Tour",
        "btn_rate_feedback": "Rate & Feedback ★",

        // Onboarding 3-Step Flow
        "ob_skip": "Skip",
        "ob_back": "Back",
        "ob_next": "Next",
        "ob_finish": "Start Using Equiliser Pro",
        "ob_step1_badge": "STEP 1 OF 3 • STUDIO 64-BIT vDSP ENGINE",
        "ob_step1_title": "Transform Mac Audio Across Every App",
        "ob_step1_desc": "Driverless macOS 14.2+ CoreAudio Process Tap with 10-band spline EQ, 150ms click-free crossfade, 50 AutoEq headphone profiles, Karaoke Vocal Remover & instant English/Hindi UI.",
        "ob_step2_badge": "STEP 2 OF 3 • INTERACTIVE LIVE SOUND TEST",
        "ob_step2_title": "Audition Presets & Animated Spline EQ Live",
        "ob_step2_desc": "Click any preset below to watch the 60/120Hz EQ curve morph and play a 2.5-second studio harmonic chord directly through the 64-bit vDSP engine.",
        "ob_play_sample": "Play 2.5s Studio Test Chord",
        "ob_stop_sample": "Stop Test Chord",
        "ob_step3_badge": "STEP 3 OF 3 • MENU BAR, PERMISSION & BLUETOOTH",
        "ob_step3_title": "Enable Driverless System DSP & Smart Automation",
        "ob_step3_desc": "Equiliser Pro uses macOS System Audio Recording Only (zero microphone access, zero virtual drivers) and suspends automatically after 15 minutes of silence to save MacBook battery.",

        // What's New in Version 3
        "wn_badge": "VERSION 3 • MAJOR MACOS RELEASE",
        "wn_title": "What's New in Equiliser Pro — Version 3",
        "wn_subtitle": "Lightweight Menu Bar persistence, 150ms zero-click EQ crossfades, 50 AutoEq headphone profiles, Per-App EQ, Auto Call Clarity, Karaoke & full Hindi localization.",
        "wn_1_title": "Menu Bar Persistence & 15-Min Smart Idle Auto-Suspend",
        "wn_1_desc": "Runs silently in the macOS Menu Bar when closed, supports Launch at Login, pauses DSP after 15 min of silence, and wakes instantly on audio.",
        "wn_2_title": "Enhanced Smart Auto Mode with 150ms Click-Free Crossfade",
        "wn_2_desc": "Detects active apps & output devices (Built-in Speakers, Bluetooth Headphones, USB DAC) with sample-accurate 150ms biquad crossfading.",
        "wn_3_title": "50 AutoEq Headphone Profiles + Bluetooth Auto-Preset",
        "wn_3_desc": "Instant search & category filters for Sony XM5/XM4, AirPods Pro 2/3, Buds2 Pro, Momentum 4, ATH-M50x, boAt, OnePlus & Nothing with auto-connect/revert.",
        "wn_4_title": "Per-App EQ Bindings & Auto Call Clarity",
        "wn_4_desc": "Bind presets to Spotify, Apple Music, Safari, Chrome, VLC & auto-boost 1–4 kHz speech clarity during Zoom, FaceTime, Meet & Teams calls.",
        "wn_5_title": "Quick Sliders, Sleep Timer, Karaoke, Safe Booster & .eqpro Share",
        "wn_5_desc": "Home Bass/Preamp sliders, 23 genre presets, 15s fade-out Sleep Timer, 300 Hz–3.5 kHz Vocal Remover, Safe Volume Booster, Community Hub & .eqpro export.",
        "wn_6_title": "60/120Hz Spline Animations & Instant Hindi / English Switcher",
        "wn_6_desc": "Smooth cubic spline EQ curve transitions, spring micro-interactions, and instant in-app हिंदी / English localization.",
        "wn_cta": "Explore Equiliser Pro — Version 3",

        // Delayed Rating Prompt (3 Days & 5+ Sessions)
        "rate_title": "Enjoying Equiliser Pro — Version 3?",
        "rate_body": "You've used Equiliser Pro across multiple listening sessions! Your rating or feedback helps us keep building driverless audiophile tools for macOS.",
        "rate_now": "Rate 5★ / Send Feedback",
        "rate_later": "Remind Me Later",
        "rate_never": "No Thanks"
    ]

    private static let hiTable: [String: String] = [
        // App & Version
        "app_title": "इक्वलाइज़र प्रो",
        "version_label": "Version 3 (संस्करण 3)",
        "about_subtitle": "macOS के लिए Equiliser Pro • Version 3 • 64-बिट Apple Silicon vDSP",
        "status_dsp_on": "M-सीरीज़ vDSP सक्रिय",
        "status_bypassed": "बंद (बायपास)",
        "status_app_nap": "आइडल 0.0% CPU",
        "status_auto_suspend": "15 मि. आइडल सस्पेंड",
        "status_live_stream": "लाइव स्ट्रीम",
        "status_call_clarity": "कॉल क्लैरिटी चालू",
        "status_karaoke": "कराओके चालू",
        "status_bt_auto": "ब्लूटूथ ऑटो-प्रीसेट",
        "status_per_app": "प्रति-ऐप EQ",
        "status_boost_active": "वॉल्यूम बूस्ट",

        // Header & Top Tabs
        "auto_route": "ऑटो-रूट",
        "system_dsp_on": "सिस्टम DSP चालू",
        "start_system_dsp": "सिस्टम DSP शुरू करें",
        "stop_system_dsp": "सिस्टम DSP रोकें",
        "quick_guide": "? त्वरित गाइड",
        "dsp_on": "DSP चालू",
        "dsp_off": "बायपास",
        "tab_all": "पूरा स्टूडियो",
        "tab_eq": "EQ और त्वरित",
        "tab_headphones": "50 AutoEQ और BT",
        "tab_apps": "प्रति-ऐप और कॉल",
        "tab_tools": "कराओके, बूस्ट और कम्युनिटी",

        // Sidebar & Presets
        "sidebar_presets_title": "ऑडियोफ़ाइल प्रीसेट",
        "save_custom_preset": "कस्टम प्रीसेट सेव करें",
        "edit_custom_preset": "कस्टम प्रीसेट संपादित करें",
        "preset_name_placeholder": "प्रीसेट का नाम",
        "preset_subtitle_placeholder": "विवरण / नोट्स",
        "search_presets_hint": "बॉलीवुड, रॉक, पॉप, EDM, गेमिंग, पॉडकास्ट खोजें…",
        "smart_auto_title": "स्मार्ट ऑटो मोड (150ms क्रॉसफ़ेड)",
        "smart_auto_sub": "सक्रिय ऐप, गाने की शैली और आउटपुट डिवाइस के अनुसार EQ बदलता है",
        "btn_import_eqpro": ".eqpro / AutoEQ इम्पोर्ट",
        "btn_export_eqpro": ".eqpro शेयर करें",
        "btn_backup_json": "पूर्ण JSON बैकअप",
        "btn_restore_json": "JSON बैकअप रीस्टोर",
        "btn_community_hub": "कम्युनिटी प्रीसेट हब",
        "btn_save": "सेव करें",
        "btn_update": "कर्व और नाम अपडेट करें",
        "btn_cancel": "रद्द करें",
        "btn_delete": "हटाएं",
        "btn_close": "बंद करें",
        "btn_got_it": "समझ गया",

        // Quick Controls & Sleep Timer (Home View)
        "header_quick_controls": "त्वरित बेस बूस्ट, प्रीएम्प गेन और स्लीप टाइमर",
        "bass_boost": "बेस बूस्ट (Bass Boost)",
        "bass_boost_sub": "< 90 Hz गहरा सब-बेस शेल्फ़ और पंच",
        "preamp_gain": "प्रीएम्प गेन (Preamp)",
        "auto_preamp_short": "ऑटो हेडरूम",
        "sleep_timer": "स्लीप टाइमर",
        "sleep_off": "बंद",
        "sleep_fading": "15 सेकंड स्मूद फ़ेड-आउट…",
        "sleep_custom_min": "कस्टम मिनट",
        "sleep_start": "शुरू करें",
        "sleep_extend_5m": "+5 मि.",
        "sleep_cancel": "रद्द करें",

        // Frequency Response & 10-Band EQ
        "header_freq_response": "64-बिट vDSP स्प्लाइन फ़्रीक्वेंसी कर्व (150ms स्मूद क्रॉसफ़ेड)",
        "header_10_band": "10-बैंड पैरामेट्रिक इक्वलाइज़र (31 Hz – 16 kHz)",
        "btn_reset_flat": "फ़्लैट रीसेट",
        "limiter_safe": "-0.1 dBFS सुरक्षित",
        "clip_risk": "क्लिपिंग जोखिम",
        "headroom_ok": "हेडरूम ठीक",

        // Themes & Visualizer
        "header_themes": "बैकग्राउंड थीम्स और अडैप्टिव कलर्स",
        "header_visualizer": "प्रो-मोशन 8-मोड लाइव स्पेक्ट्रम और हाई-रेज़ इंजन",
        "open_audio_file": "FLAC / ALAC / MP3 खोलें",

        // Karaoke, Volume Booster, Spatial & Dynamics
        "header_dynamics_spatial": "डायनामिक्स, कराओके वोकल रिमूवर और सेफ़ वॉल्यूम बूस्टर",
        "karaoke_title": "कराओके / वोकल रिमूवर (300 Hz – 3.5 kHz वोकल कट)",
        "karaoke_sub": "स्टीरियो म्यूज़िक और बेस बचाते हुए सेंटर वोकल्स को कम करता है",
        "karaoke_depth": "वोकल कट गहराई",
        "volume_booster_title": "वॉल्यूम बूस्टर (100% – 200%)",
        "volume_booster_sub": "-0.1 dBFS सेफ़ लिमिटर सुरक्षा के साथ साफ़ आवाज़ बूस्ट",
        "volume_warning_title": "उच्च वॉल्यूम बूस्टर सुरक्षा चेतावनी",
        "volume_warning_body": "100% से अधिक वॉल्यूम बूस्ट करने पर आवाज़ सामान्य macOS स्तर से तेज़ हो जाती है। अधिक समय तक तेज़ आवाज़ में सुनना कानों या MacBook स्पीकर को नुकसान पहुँचा सकता है। सुरक्षा के लिए -0.1 dBFS सेफ़ लिमिटर स्वतः चालू रहेगा।",
        "volume_warning_accept": "मैं समझता हूँ — सेफ़ बूस्ट चालू करें",

        // Menu Bar, Idle Auto-Suspend & Lifecycle
        "header_menubar_lifecycle": "मेनू बार बैकग्राउंड मोड, 15 मि. आइडल सस्पेंड और एज ग्लो",
        "keep_in_menubar": "विंडो बंद होने पर मेनू बार में चालू रखें (Dock आइकन छुपाएं)",
        "launch_at_login": "लॉगिन पर स्वतः शुरू करें (SMAppService)",
        "idle_suspend_title": "स्मार्ट आइडल ऑटो-सस्पेंड (15 मिनट सन्नाटे पर बैटरी सेवर)",
        "idle_suspend_sub": "15 मिनट कोई ऑडियो न चलने पर DSP स्वतः रुक जाता है और आवाज़ शुरू होते ही तुरंत चालू हो जाता है",

        // 50 AutoEQ & Bluetooth Auto-Preset
        "header_autoeq": "50 AUTOEQ हेडफ़ोन प्रोफ़ाइल और ब्लूटूथ ऑटो-प्रीसेट",
        "search_autoeq_hint": "Sony XM5, AirPods Pro 2/3, Buds2 Pro, Momentum 4, boAt, Nothing खोजें…",
        "bt_auto_toggle": "ब्लूटूथ ऑटो-प्रीसेट (कनेक्ट होने पर लागू करें और हटने पर पूर्ववत करें)",
        "bt_bind_current": "वर्तमान प्रीसेट और AutoEQ को जुड़े ब्लूटूथ हेडफ़ोन से जोड़ें",
        "bt_linked_devices": "जुड़े हुए ब्लूटूथ हेडफ़ोन",

        // Per-App EQ & Auto Call Clarity
        "header_per_app": "प्रति-ऐप EQ प्रोफ़ाइल, मिक्सर और ऑटो कॉल क्लैरिटी",
        "call_clarity_title": "ऑटो कॉल क्लैरिटी (Zoom, FaceTime, Meet, Teams)",
        "call_clarity_sub": "कॉल शुरू होते ही 1–4 kHz आवाज़ स्पष्टता बढ़ाता है और कॉल समाप्त होने पर म्यूज़िक प्रीसेट वापस लाता है",
        "per_app_quick_bind": "त्वरित ऐप प्रीसेट बाइंडिंग (Spotify, Apple Music, Safari, Chrome, VLC, Zoom, FaceTime)",

        // Community Presets & Share/Backup
        "header_community": "कम्युनिटी प्रीसेट हब और .EQPRO शेयर / बैकअप",
        "community_refresh": "फ़ीड रीफ़्रेश करें",
        "community_apply": "लागू करें",
        "community_save": "कस्टम सेव",
        "community_submit": "सबमिशन JSON कॉपी करें",
        "share_code_placeholder": "eqpro:// लिंक, EQPRO1: कोड या AutoEQ टेक्स्ट पेस्ट करें…",
        "btn_import_code": "कोड इम्पोर्ट करें",
        "btn_copy_eqpro_link": ".eqpro शेयर लिंक कॉपी करें",

        // Language, About, Onboarding, What's New & Rating
        "header_about": "भाषा (EN / हिंदी) और EQUILISER PRO जानकारी",
        "app_language": "ऐप की भाषा / App Language",
        "btn_whats_new": "Version 3 में नया क्या है",
        "btn_onboarding": "3-चरण सेटअप गाइड",
        "btn_rate_feedback": "रेटिंग और सुझाव ★",

        // Onboarding 3-Step Flow
        "ob_skip": "छोड़ें",
        "ob_back": "पीछे",
        "ob_next": "आगे",
        "ob_finish": "Equiliser Pro शुरू करें",
        "ob_step1_badge": "चरण 1 / 3 • स्टूडियो 64-बिट vDSP इंजन",
        "ob_step1_title": "हर Mac ऐप के साउंड को नया रूप दें",
        "ob_step1_desc": "बिना किसी वर्चुअल ड्राइवर के macOS 14.2+ CoreAudio Process Tap, 10-बैंड स्प्लाइन EQ, 150ms स्मूद क्रॉसफ़ेड, 50 AutoEq हेडफ़ोन प्रोफ़ाइल, कराओके वोकल रिमूवर और हिंदी/English UI।",
        "ob_step2_badge": "चरण 2 / 3 • इंटरैक्टिव लाइव साउंड टेस्ट",
        "ob_step2_title": "लाइव प्रीसेट और स्प्लाइन EQ कर्व अभी सुनें",
        "ob_step2_desc": "नीचे किसी भी प्रीसेट पर क्लिक करें, 60/120Hz एनीमेटेड EQ कर्व देखें और 2.5 सेकंड का स्टूडियो कॉर्ड सैंपल सुनें।",
        "ob_play_sample": "2.5s स्टूडियो टेस्ट साउंड चलाएं",
        "ob_stop_sample": "टेस्ट साउंड रोकें",
        "ob_step3_badge": "चरण 3 / 3 • मेनू बार, अनुमति और ब्लूटूथ",
        "ob_step3_title": "ड्राइवर-रहित सिस्टम DSP और स्मार्ट ऑटोमेशन चालू करें",
        "ob_step3_desc": "Equiliser Pro केवल macOS System Audio Recording का उपयोग करता है (माइक्रोफ़ोन का कभी नहीं) और MacBook बैटरी बचाने के लिए 15 मिनट सन्नाटे के बाद स्वतः सस्पेंड हो जाता है।",

        // What's New in Version 3
        "wn_badge": "VERSION 3 • प्रमुख MACOS अपडेट",
        "wn_title": "Equiliser Pro — Version 3 में नया क्या है",
        "wn_subtitle": "हल्का मेनू बार बैकग्राउंड मोड, 150ms क्लिक-रहित EQ क्रॉसफ़ेड, 50 AutoEq हेडफ़ोन प्रोफ़ाइल, प्रति-ऐप EQ, ऑटो कॉल क्लैरिटी, कराओके और पूर्ण हिंदी UI।",
        "wn_1_title": "मेनू बार बैकग्राउंड मोड और 15-मिनट स्मार्ट आइडल ऑटो-सस्पेंड",
        "wn_1_desc": "विंडो बंद होने पर भी मेनू बार में शांत रूप से चलता है, 15 मिनट सन्नाटे पर DSP रोककर बैटरी बचाता है और ऑडियो शुरू होते ही तुरंत जागता है।",
        "wn_2_title": "150ms स्मूद क्रॉसफ़ेड के साथ उन्नत स्मार्ट ऑटो मोड",
        "wn_2_desc": "सक्रिय ऐप और आउटपुट डिवाइस (Built-in Speakers, Bluetooth Headphones, USB DAC) पहचानकर बिना किसी क्लिक के 150ms में EQ बदलता है।",
        "wn_3_title": "50 AutoEq हेडफ़ोन प्रोफ़ाइल + ब्लूटूथ ऑटो-प्रीसेट",
        "wn_3_desc": "Sony XM5/XM4, AirPods Pro 2/3, Buds2 Pro, Momentum 4, ATH-M50x, boAt, OnePlus और Nothing के लिए तुरंत खोज व कनेक्ट/डिस्कनेक्ट ऑटो-स्विच।",
        "wn_4_title": "प्रति-ऐप EQ बाइंडिंग और ऑटो कॉल क्लैरिटी",
        "wn_4_desc": "Spotify, Apple Music, Safari, Chrome, VLC के लिए अलग प्रीसेट और Zoom, FaceTime, Meet व Teams कॉल में स्वतः 1–4 kHz स्पष्ट आवाज़।",
        "wn_5_title": "त्वरित स्लाइडर, स्लीप टाइमर, कराओके, सेफ़ बूस्टर और .eqpro शेयर",
        "wn_5_desc": "होम बेस/प्रीएम्प स्लाइडर, 23 शैलियाँ, 15s फ़ेड-आउट स्लीप टाइमर, 300 Hz–3.5 kHz वोकल रिमूवर, सेफ़ वॉल्यूम बूस्टर और कम्युनिटी हब।",
        "wn_6_title": "60/120Hz स्प्लाइन एनीमेशन और तुरंत हिंदी / English स्विचर",
        "wn_6_desc": "मखमली स्प्लाइन EQ कर्व ट्रांज़िशन और बिना ऐप रीस्टार्ट किए तुरंत हिंदी व English भाषा बदलाव।",
        "wn_cta": "Equiliser Pro — Version 3 एक्सप्लोर करें",

        // Delayed Rating Prompt (3 Days & 5+ Sessions)
        "rate_title": "क्या आपको Equiliser Pro — Version 3 पसंद आ रहा है?",
        "rate_body": "आप कई सेशन से Equiliser Pro पर अपना साउंड ट्यून कर रहे हैं! आपकी रेटिंग और फ़ीडबैक हमें macOS के लिए और बेहतरीन ऑडियो टूल बनाने में मदद करते हैं।",
        "rate_now": "5★ रेट करें / सुझाव भेजें",
        "rate_later": "बाद में याद दिलाएं",
        "rate_never": "नहीं, धन्यवाद"
    ]

    public static func tr(_ key: String, language: AppLanguage) -> String {
        switch language {
        case .english:
            return enTable[key] ?? key
        case .hindi:
            return hiTable[key] ?? enTable[key] ?? key
        }
    }

    public static var allKeys: Set<String> {
        Set(enTable.keys)
    }

    public static func hasCompleteParity() -> Bool {
        Set(enTable.keys) == Set(hiTable.keys) &&
        enTable.values.allSatisfy { !$0.isEmpty } &&
        hiTable.values.allSatisfy { !$0.isEmpty }
    }
}
