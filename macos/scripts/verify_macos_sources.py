#!/usr/bin/env python3
"""Deterministic static, architectural & cross-platform parity verifier for Equiliser Pro macOS — Version 3."""
from __future__ import annotations

import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]


def extract_preset_ids(text: str) -> list[str]:
    return re.findall(r'id\s*[:=]\s*"([a-z0-9_]+)"', text)


def check_balanced_delimiters(path: Path, text: str) -> None:
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    i = 0
    n = len(text)
    while i < n:
        # Line comment
        if text[i : i + 2] == "//":
            nl = text.find("\n", i + 2)
            i = n if nl == -1 else nl + 1
            continue
        # Block comment
        if text[i : i + 2] == "/*":
            end = text.find("*/", i + 2)
            i = n if end == -1 else end + 2
            continue
        # Raw string #"..."#
        if text[i : i + 2] == '#"':
            end = text.find('"#', i + 2)
            if end == -1:
                raise AssertionError(f"Unterminated raw string in {path} near offset {i}")
            i = end + 2
            continue
        # Standard string "..."
        if text[i] == '"':
            i += 1
            while i < n and text[i] != '"':
                if text[i] == "\\":
                    i += 2
                else:
                    i += 1
            i += 1
            continue
        ch = text[i]
        if ch in "([{":
            stack.append(ch)
        elif ch in ")]}":
            if not stack or stack[-1] != pairs[ch]:
                raise AssertionError(f"Unbalanced '{ch}' in {path} near offset {i}")
            stack.pop()
        i += 1
    if stack:
        raise AssertionError(f"Unclosed delimiters {stack} in {path}")


def parse_swift_l10n_keys(text: str, table_name: str) -> dict[str, str]:
    pattern = rf"{table_name}\s*:\s*\[String:\s*String\]\s*=\s*\[(.*?)\n\s*\]"
    match = re.search(pattern, text, flags=re.DOTALL)
    assert match, f"Could not locate {table_name} in MacLocalization.swift"
    body = match.group(1)
    pairs = re.findall(r'"([^"]+)"\s*:\s*"((?:\\.|[^"\\])*)"', body)
    return dict(pairs)


def main() -> int:
    macos_dir = REPO_ROOT / "macos"
    menubar_dir = REPO_ROOT / "EquiliserMac"

    # 1. Verify Package.swift & balanced syntax across all Swift files in macos/ and EquiliserMac/
    pkg_swift = macos_dir / "Package.swift"
    menubar_pkg = menubar_dir / "Package.swift"
    assert pkg_swift.is_file(), "Missing macos/Package.swift"
    assert menubar_pkg.is_file(), "Missing EquiliserMac/Package.swift"

    swift_files = sorted((macos_dir / "Sources").rglob("*.swift"))
    menubar_swift = sorted((menubar_dir / "Sources").rglob("*.swift"))
    assert len(swift_files) >= 12, f"Expected >= 12 Swift files in macos/, found {len(swift_files)}"
    assert len(menubar_swift) >= 6, f"Expected >= 6 Swift files in EquiliserMac/, found {len(menubar_swift)}"

    for sf in [pkg_swift, *swift_files, menubar_pkg, *menubar_swift]:
        content = sf.read_text(encoding="utf-8")
        assert len(content.strip()) > 100, f"Unexpectedly short Swift file: {sf}"
        check_balanced_delimiters(sf, content)
        # Ensure zero @State / @Observable macro usage for Xcode CommandLineTools swiftc compatibility
        assert "@Observable" not in content, f"Avoid @Observable macro in {sf} for CLT compatibility"
        assert not re.search(r"@State\s+", content), f"Use @StateObject instead of @State in {sf}"

    # 2. Requirement 1: Version Bump (MARKETING_VERSION = 3, CURRENT_PROJECT_VERSION = 3, Version 3 About label)
    for plist_path, expected_bundle_id in [
        (macos_dir / "Resources" / "Info.plist", "com.equiliser.dsp.mac"),
        (menubar_dir / "Resources" / "Info.plist", "com.equiliser.pro.menubar"),
    ]:
        with plist_path.open("rb") as fp:
            pl = plistlib.load(fp)
        assert pl["CFBundleIdentifier"] == expected_bundle_id
        assert pl["CFBundleShortVersionString"] == "3", f"Expected CFBundleShortVersionString='3' in {plist_path}"
        assert pl["CFBundleVersion"] == "3", f"Expected CFBundleVersion='3' in {plist_path}"
        assert pl["MARKETING_VERSION"] == "3", f"Expected MARKETING_VERSION='3' in {plist_path}"
        assert pl["CURRENT_PROJECT_VERSION"] == "3", f"Expected CURRENT_PROJECT_VERSION='3' in {plist_path}"
        assert "1.0.3" not in plist_path.read_text(encoding="utf-8"), f"Forbidden 1.0.3 found in {plist_path}"
        assert "NSMicrophoneUsageDescription" not in pl, f"NSMicrophoneUsageDescription must not exist in {plist_path}"
        assert pl.get("CFBundleLocalizations") == ["en", "hi"], f"Expected ['en', 'hi'] localizations in {plist_path}"

    for xcconfig in [
        macos_dir / "Resources" / "Version.xcconfig",
        menubar_dir / "Resources" / "Version.xcconfig",
    ]:
        xc_txt = xcconfig.read_text(encoding="utf-8")
        assert "MARKETING_VERSION = 3" in xc_txt
        assert "CURRENT_PROJECT_VERSION = 3" in xc_txt

    with (menubar_dir / "Resources" / "Info.plist").open("rb") as mfp:
        assert plistlib.load(mfp).get("LSUIElement") is True

    models_txt = (macos_dir / "Sources/EquiliserMac/Models/MacDspModels.swift").read_text(encoding="utf-8")
    main_ui_txt = (macos_dir / "Sources/EquiliserMac/UI/SafariTranslucentMainView.swift").read_text(encoding="utf-8")
    assert 'aboutVersionDisplay: String = "Version 3"' in models_txt
    assert "Equiliser Pro — \\(DspConstants.aboutVersionDisplay)" in main_ui_txt

    # 3. Requirement 2: Menu Bar Persistence, Launch at Login, 15-min Idle Auto-Suspend & 150ms Crossfade
    assert "ServiceManagement" in pkg_swift.read_text(encoding="utf-8")
    assert "CoreBluetooth" in pkg_swift.read_text(encoding="utf-8")
    assert "CoreBluetooth" in menubar_pkg.read_text(encoding="utf-8")

    store_txt = (macos_dir / "Sources/EquiliserMac/UI/EquiliserStore.swift").read_text(encoding="utf-8")
    app_txt = (macos_dir / "Sources/EquiliserMac/EquiliserMacApp.swift").read_text(encoding="utf-8")
    engine_txt = (macos_dir / "Sources/EquiliserMac/DSP/CoreAudioSystemEngine.swift").read_text(encoding="utf-8")
    kernel_txt = (macos_dir / "Sources/EquiliserMac/DSP/AccelerateDspKernel.swift").read_text(encoding="utf-8")
    m4_engine_txt = (menubar_dir / "Sources/EquiliserMenuBar/Audio/M4AudioDspEngine.swift").read_text(encoding="utf-8")

    assert "SMAppService.mainApp" in store_txt
    assert "NSApp.setActivationPolicy(.accessory)" in app_txt
    assert "defaultIdleAutoSuspendSec: Double = 15.0 * 60.0" in models_txt
    assert "crossfadeDurationSec: Double = 0.150" in models_txt
    assert "crossfadeRemainingFrames" in kernel_txt and "prevBiquadSetup" in kernel_txt
    assert "crossfadeEqParameters" in m4_engine_txt
    assert "Built-in Speakers" in models_txt and "Bluetooth Headphones" in models_txt and "USB DAC" in models_txt
    assert "AudioHardwareCreateProcessTap" in engine_txt and "CATapDescription" in engine_txt
    assert "AVCaptureDevice" not in engine_txt and "AVCaptureDevice" not in store_txt

    # 4. Requirement 3: 50 AutoEq Headphone Profiles + Bluetooth Auto-Preset
    autoeq_txt = (macos_dir / "Sources/EquiliserMac/Presets/AutoEqDatabase.swift").read_text(encoding="utf-8")
    autoeq_ids = extract_preset_ids(autoeq_txt)
    # Exclude local function return `"autoeq_\(profile.id)"` (won't match [a-z0-9_]+ due to backslash)
    assert len(autoeq_ids) == 50, f"Expected 50 AutoEq profiles in macos/, got {len(autoeq_ids)}"
    assert len(set(autoeq_ids)) == 50, "Duplicate AutoEq IDs detected in AutoEqDatabase.swift"

    required_autoeq_models = [
        "sony_wh1000xm5",
        "sony_wh1000xm4",
        "apple_airpods_pro_2",
        "apple_airpods_pro_3",
        "samsung_buds2_pro",
        "sennheiser_momentum_4",
        "sennheiser_hd560s",
        "ath_m50x",
        "boat_nirvana_ion",
        "oneplus_buds_pro_2",
        "nothing_ear_2024",
    ]
    for req_id in required_autoeq_models:
        assert req_id in autoeq_ids, f"Missing required AutoEq profile {req_id}"

    menubar_shared_txt = (menubar_dir / "Sources/EquiliserMenuBar/Presets/SharedPresets.swift").read_text(encoding="utf-8")
    menubar_autoeq_section = menubar_shared_txt.split("autoEqCatalog")[1]
    menubar_autoeq_ids = extract_preset_ids(menubar_autoeq_section)
    assert len(menubar_autoeq_ids) == 50, f"Expected 50 AutoEq profiles in EquiliserMac/, got {len(menubar_autoeq_ids)}"
    assert "CBCentralManager" in engine_txt and "bluetoothPresetBindings" in store_txt and "preBluetoothSnapshot" in store_txt

    # 5. Requirement 4: Per-App EQ Profiles & Auto Call Clarity
    for app_bid in [
        "com.spotify.client",
        "com.apple.Music",
        "com.apple.Safari",
        "com.google.Chrome",
        "org.videolan.vlc",
        "us.zoom.xos",
        "com.apple.FaceTime",
        "com.microsoft.teams2",
    ]:
        assert app_bid in models_txt, f"Missing app binding catalog entry {app_bid}"
    assert "kAudioProcessPropertyIsRunningInput" in engine_txt
    assert "detectActiveCallProcess" in engine_txt
    assert "isCallClarityActive" in store_txt

    # 6. Requirement 5: Quick Sliders, 23 Built-in Presets, Sleep Timer, Karaoke, Safe Booster, Community & .eqpro
    kt_presets = set(
        extract_preset_ids(
            (REPO_ROOT / "app/src/main/java/com/equiliser/dsp/preset/BuiltInPresets.kt").read_text(encoding="utf-8")
        )
    )
    swift_presets = set(
        extract_preset_ids(
            (macos_dir / "Sources/EquiliserMac/Presets/MacBuiltInPresets.swift").read_text(encoding="utf-8")
        )
    )
    menubar_builtin_section = menubar_shared_txt.split("autoEqCatalog")[0]
    menubar_presets = set(extract_preset_ids(menubar_builtin_section))

    assert len(swift_presets) == 23, f"Expected 23 macOS built-in presets, got {len(swift_presets)}"
    assert kt_presets == swift_presets, f"Android vs macOS preset mismatch: {kt_presets ^ swift_presets}"
    assert menubar_presets == swift_presets, f"EquiliserMac vs macos preset mismatch: {menubar_presets ^ swift_presets}"

    for genre_id in [
        "bollywood_hindi_vocals",
        "rock_metal_clarity",
        "pop_modern_radio",
        "classical_orchestral_hall",
        "hip_hop_808_boom",
        "punchy_club_edm",
        "competitive_gaming_fps",
        "podcast_clear_speech",
        "call_voice_clarity",
    ]:
        assert genre_id in swift_presets, f"Missing required genre preset {genre_id}"

    share_comm_txt = (macos_dir / "Sources/EquiliserMac/Presets/MacPresetShareAndCommunity.swift").read_text(encoding="utf-8")
    biquad_txt = (macos_dir / "Sources/EquiliserMac/DSP/BiquadTransferMath.swift").read_text(encoding="utf-8")
    assert "karaokeMidVocalCutSections" in biquad_txt and "karaokeEnabled" in kernel_txt
    assert "startSleepTimer" in store_txt and "sleepFadeOutDurationSec: Double = 15.0" in models_txt
    assert "requestVolumeBoost" in store_txt and "showVolumeBoostWarningAlert" in store_txt
    assert "equiliser_pro_preset" in models_txt and "eqpro://preset?data=" in share_comm_txt
    assert "updateCustomPreset" in store_txt and "deleteCustomPreset" in store_txt

    comm_json = json.loads((macos_dir / "Resources/community_presets.json").read_text(encoding="utf-8"))
    assert len(comm_json["presets"]) >= 10, "Expected >= 10 bundled community presets"

    # 7. Requirement 6: Animated 60/120Hz Spline UI, Complete Hindi & English Localization, Onboarding, Rating & What's New
    canvas_txt = (macos_dir / "Sources/EquiliserMac/UI/MacVisualizerCanvasView.swift").read_text(encoding="utf-8")
    modals_txt = (macos_dir / "Sources/EquiliserMac/UI/MacOnboardingAndModals.swift").read_text(encoding="utf-8")
    l10n_txt = (macos_dir / "Sources/EquiliserMac/Models/MacLocalization.swift").read_text(encoding="utf-8")

    assert "AnimatableEqCurveVector: VectorArithmetic" in canvas_txt
    assert "addCurve(" in canvas_txt, "Missing cubic Bezier spline curve interpolation"

    en_keys = parse_swift_l10n_keys(l10n_txt, "enTable")
    hi_keys = parse_swift_l10n_keys(l10n_txt, "hiTable")
    assert len(en_keys) >= 95, f"Expected >= 95 localized UI keys, got {len(en_keys)}"
    assert set(en_keys.keys()) == set(hi_keys.keys()), f"EN vs HI key mismatch: {set(en_keys.keys()) ^ set(hi_keys.keys())}"
    devanagari_count = sum(1 for val in hi_keys.values() if re.search(r"[\u0900-\u097F]", val))
    assert devanagari_count >= 90, f"Expected Devanagari Hindi translations across catalog, found {devanagari_count}"
    assert en_keys["wn_title"] == "What's New in Equiliser Pro — Version 3"

    assert (macos_dir / "Resources/en.lproj/Localizable.strings").is_file()
    assert (macos_dir / "Resources/hi.lproj/Localizable.strings").is_file()
    assert "MacInteractiveOnboardingSheet" in modals_txt
    assert "MacWhatsNewVersion3Sheet" in modals_txt
    assert "MacDelayedRatingBannerView" in modals_txt
    assert "minDaysBeforeRating: Int64 = 3" in share_comm_txt
    assert "minSessionsBeforeRating: Int = 5" in share_comm_txt

    # 8. Requirement 7: DMG Packaging Scripts & Gatekeeper Instructions
    for script_path in [
        macos_dir / "scripts" / "install_m4_mac.sh",
        macos_dir / "scripts" / "build_dmg.sh",
        menubar_dir / "build_mac.sh",
    ]:
        res = subprocess.run(["bash", "-n", str(script_path)], capture_output=True, text=True, check=False)
        if res.returncode != 0:
            raise AssertionError(f"bash -n failed on {script_path}: {res.stderr}")

    build_dmg_txt = (macos_dir / "scripts" / "build_dmg.sh").read_text(encoding="utf-8")
    gatekeeper_txt = (macos_dir / "Resources" / "GATEKEEPER_INSTRUCTIONS.txt").read_text(encoding="utf-8")
    assert 'DMG_OUT="${RELEASES_DIR}/Equiliser-Pro-v3-macOS.dmg"' in build_dmg_txt
    assert "GATEKEEPER_INSTRUCTIONS.txt" in build_dmg_txt
    assert "xattr -cr" in gatekeeper_txt and "Gatekeeper" in gatekeeper_txt

    print(
        json.dumps(
            {
                "status": "PASS",
                "marketing_version": "3",
                "current_project_version": "3",
                "macos_swift_files_verified": len(swift_files) + 1,
                "menubar_swift_files_verified": len(menubar_swift) + 1,
                "builtin_presets_synced": len(swift_presets),
                "autoeq_profiles_verified": len(autoeq_ids),
                "community_presets_bundled": len(comm_json["presets"]),
                "bilingual_en_hi_keys": len(en_keys),
                "dmg_target": "releases/Equiliser-Pro-v3-macOS.dmg",
            }
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
