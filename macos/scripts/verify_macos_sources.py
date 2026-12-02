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

    # 2. Validate macOS Info.plist XML via stdlib plistlib
    info_plist_path = macos_dir / "Resources" / "Info.plist"
    with info_plist_path.open("rb") as fp:
        plist = plistlib.load(fp)
    assert plist["CFBundleIdentifier"] == "com.equiliser.dsp.mac"
    assert plist["CFBundleExecutable"] == "EquiliserMac"
    assert plist["CFBundleShortVersionString"] == "2.2.0"
    assert plist["LSMinimumSystemVersion"] == "14.0"

    # 3. Validate install_m4_mac.sh bash syntax
    installer = macos_dir / "scripts" / "install_m4_mac.sh"
    res = subprocess.run(["bash", "-n", str(installer)], capture_output=True, text=True, check=False)
    if res.returncode != 0:
        raise AssertionError(f"bash -n failed on {installer}: {res.stderr}")

    # 4. Verify 100% Preset ID parity across Android (Kotlin), macOS (Swift), and Safari (ESM)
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

    # 5. Verify Safari manifest JSON
    manifest = json.loads((REPO_ROOT / "safari/extension/manifest.json").read_text(encoding="utf-8"))
    assert manifest["version"] == "2.2.0"

    print(
        json.dumps(
            {
                "status": "PASS",
                "swift_files_checked": len(swift_files) + 1,
                "cross_platform_presets_synced": len(swift_presets),
                "plist_bundle_id": plist["CFBundleIdentifier"],
                "safari_manifest_version": manifest["manifest_version"],
            }
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
