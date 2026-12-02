#!/usr/bin/env python3
"""Deterministic static & cross-platform parity verifier for macOS M-Series & Safari sources."""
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
    # Strip line comments and simple double-quoted string literals before checking braces
    cleaned = re.sub(r"//.*", "", text)
    cleaned = re.sub(r'"(?:\\.|[^"\\])*"', '""', cleaned)
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for idx, ch in enumerate(cleaned):
        if ch in "([{":
            stack.append(ch)
        elif ch in ")]}":
            if not stack or stack[-1] != pairs[ch]:
                raise AssertionError(f"Unbalanced '{ch}' in {path} near offset {idx}")
            stack.pop()
    if stack:
        raise AssertionError(f"Unclosed delimiters {stack} in {path}")


def main() -> int:
    # 1. Verify Package.swift and all Swift source files exist & have balanced syntax delimiters
    macos_dir = REPO_ROOT / "macos"
    pkg_swift = macos_dir / "Package.swift"
    assert pkg_swift.is_file(), "Missing macos/Package.swift"
    swift_files = sorted((macos_dir / "Sources").rglob("*.swift"))
    assert len(swift_files) >= 8, f"Expected >= 8 Swift source files, found {len(swift_files)}"

    for sf in [pkg_swift, *swift_files]:
        content = sf.read_text(encoding="utf-8")
        assert len(content.strip()) > 100, f"Unexpectedly empty Swift file: {sf}"
        check_balanced_delimiters(sf, content)

    # 2. Validate macOS Info.plist XML & v2.3.0 native APIs
    info_plist_path = macos_dir / "Resources" / "Info.plist"
    with info_plist_path.open("rb") as fp:
        plist = plistlib.load(fp)
    assert plist["CFBundleIdentifier"] == "com.equiliser.dsp.mac"
    assert plist["CFBundleExecutable"] == "EquiliserMac"
    assert plist["CFBundleShortVersionString"] == "2.3.0"
    assert plist["LSMinimumSystemVersion"] == "14.0"

    assert "ServiceManagement" in pkg_swift.read_text(encoding="utf-8")
    store_swift = (macos_dir / "Sources/EquiliserMac/UI/EquiliserStore.swift").read_text(encoding="utf-8")
    app_swift = (macos_dir / "Sources/EquiliserMac/EquiliserMacApp.swift").read_text(encoding="utf-8")
    assert "SMAppService.mainApp" in store_swift
    assert "NSApp.setActivationPolicy(.accessory)" in app_swift

    # Check Android silent channel & ultra-low battery mode markers
    svc_kt = (REPO_ROOT / "app/src/main/java/com/equiliser/dsp/service/EquiliserDspService.kt").read_text(encoding="utf-8")
    assert "IMPORTANCE_NONE" in svc_kt, "Missing silent IMPORTANCE_NONE channel in Android service"

    # 3. Validate install_m4_mac.sh bash syntax
    installer = macos_dir / "scripts" / "install_m4_mac.sh"
    res = subprocess.run(["bash", "-n", str(installer)], capture_output=True, text=True, check=False)
    if res.returncode != 0:
        raise AssertionError(f"bash -n failed on {installer}: {res.stderr}")

    # 4. Verify 100% Preset & 6-Theme Parity across Android (Kotlin), macOS (Swift), and Safari (ESM)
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
    js_presets = set(
        extract_preset_ids((REPO_ROOT / "safari/shared/dsp_core.mjs").read_text(encoding="utf-8"))
    )

    assert len(kt_presets) == 17, f"Expected 17 Kotlin presets, got {len(kt_presets)}: {kt_presets}"
    assert kt_presets == swift_presets, f"Kotlin vs Swift preset mismatch: {kt_presets ^ swift_presets}"
    assert kt_presets == js_presets, f"Kotlin vs Safari JS preset mismatch: {kt_presets ^ js_presets}"
    assert "m4_air_speakers_master" in swift_presets

    theme_keys = [
        "AMOLED_PITCH_BLACK",
        "FROSTED_TRANSLUCENT_GLASS",
        "MIDNIGHT_CYBERPUNK_NEON",
        "WARM_STUDIO_AMBER",
        "MINIMALIST_LIGHT_SILVER",
        "CUSTOM_GRADIENT",
    ]
    kt_models = (REPO_ROOT / "app/src/main/java/com/equiliser/dsp/model/DspModels.kt").read_text(encoding="utf-8")
    swift_models = (macos_dir / "Sources/EquiliserMac/Models/MacDspModels.swift").read_text(encoding="utf-8")
    js_core = (REPO_ROOT / "safari/shared/dsp_core.mjs").read_text(encoding="utf-8")
    for tk in theme_keys:
        assert tk in kt_models, f"Missing theme {tk} in Kotlin DspModels.kt"
        assert tk in swift_models, f"Missing theme {tk} in Swift MacDspModels.swift"
        assert tk in js_core, f"Missing theme {tk} in Safari dsp_core.mjs"

    # 5. Verify Safari manifest JSON
    manifest = json.loads((REPO_ROOT / "safari/extension/manifest.json").read_text(encoding="utf-8"))
    assert manifest["version"] == "2.3.0"

    # 6. Verify 10 high-resolution PNG screenshots & README.md gallery references
    readme_txt = (REPO_ROOT / "README.md").read_text(encoding="utf-8")
    for i in range(1, 11):
        rel = f"docs/screenshots/{i:02d}.png"
        png_path = REPO_ROOT / rel
        assert png_path.is_file(), f"Missing screenshot: {rel}"
        hdr = png_path.read_bytes()[:24]
        assert hdr[:8] == b"\x89PNG\r\n\x1a\n", f"Invalid PNG header in {rel}"
        w = int.from_bytes(hdr[16:20], "big")
        h = int.from_bytes(hdr[20:24], "big")
        assert w == 1600 and h == 1000, f"Unexpected dimensions {w}x{h} in {rel}"
        assert rel in readme_txt, f"Screenshot {rel} not linked in README.md"

    print(
        json.dumps(
            {
                "status": "PASS",
                "version": manifest["version"],
                "swift_files_checked": len(swift_files) + 1,
                "cross_platform_presets_synced": len(swift_presets),
                "themes_synced": len(theme_keys),
                "screenshots_verified": 10,
                "plist_bundle_id": plist["CFBundleIdentifier"],
                "safari_manifest_version": manifest["manifest_version"],
            }
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
