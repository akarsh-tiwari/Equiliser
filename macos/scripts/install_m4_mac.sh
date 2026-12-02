#!/usr/bin/env bash
set -euo pipefail

# One-Command Native Apple Silicon (M1 / M2 / M3 / M4) Builder & App Bundle Installer
# Builds Equiliser DSP natively with ARM64 SIMD Accelerate vDSP optimizations and installs
# "/Applications/Equiliser DSP.app" + prepares the Safari Web Extension if Xcode is present.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MACOS_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${MACOS_DIR}/.." && pwd)"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: install_m4_mac.sh must be run on macOS (M1/M2/M3/M4 MacBook Air/Pro/Mac)."
  exit 1
fi

if ! command -v swift >/dev/null 2>&1; then
  echo "Xcode Command Line Tools not found. Triggering 'xcode-select --install'..."
  xcode-select --install
  exit 1
fi

ARCH="$(uname -m)"
echo "==> Building Equiliser DSP v2.2.0 for macOS (${ARCH} Apple Silicon Release)..."
cd "${MACOS_DIR}"

if [[ "${ARCH}" == "arm64" ]]; then
  swift build -c release --arch arm64 -Xswiftc -O
  BIN_PATH="${MACOS_DIR}/.build/arm64-apple-macosx/release/EquiliserMac"
  if [[ ! -f "${BIN_PATH}" ]]; then
    BIN_PATH="${MACOS_DIR}/.build/release/EquiliserMac"
  fi
else
  swift build -c release -Xswiftc -O
  BIN_PATH="${MACOS_DIR}/.build/release/EquiliserMac"
fi

APP_NAME="Equiliser DSP.app"
STAGE_DIR="${MACOS_DIR}/.build/bundle"
APP_BUNDLE="${STAGE_DIR}/${APP_NAME}"

rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/EquiliserMac"
chmod +x "${APP_BUNDLE}/Contents/MacOS/EquiliserMac"
cp "${MACOS_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"

# Ad-hoc sign so macOS Gatekeeper runs the local Apple Silicon binary cleanly without warnings
codesign --force --deep --sign - "${APP_BUNDLE}"

INSTALL_TARGET="/Applications/${APP_NAME}"
if [[ -w "/Applications" ]]; then
  rm -rf "${INSTALL_TARGET}"
  cp -R "${APP_BUNDLE}" "${INSTALL_TARGET}"
  echo "==> Installed native Apple Silicon app to: ${INSTALL_TARGET}"
else
  USER_APPS="${HOME}/Applications"
  mkdir -p "${USER_APPS}"
  INSTALL_TARGET="${USER_APPS}/${APP_NAME}"
  rm -rf "${INSTALL_TARGET}"
  cp -R "${APP_BUNDLE}" "${INSTALL_TARGET}"
  echo "==> Installed native Apple Silicon app to: ${INSTALL_TARGET}"
fi

if xcrun --find safari-web-extension-converter >/dev/null 2>&1; then
  echo "==> Full Xcode detected! Generating native Safari Web Extension project..."
  SAFARI_OUT="${MACOS_DIR}/.build/SafariExtensionProject"
  rm -rf "${SAFARI_OUT}"
  xcrun safari-web-extension-converter "${REPO_ROOT}/safari/extension" \
    --project-location "${SAFARI_OUT}" \
    --app-name "Equiliser for Safari" \
    --bundle-identifier "com.equiliser.dsp.safari" \
    --swift \
    --macos-only \
    --no-open \
    --no-prompt || true
  echo "==> Safari Extension Xcode project ready at: ${SAFARI_OUT}"
else
  echo "==> Tip: You can also open '${REPO_ROOT}/safari/studio/index.html' directly in Safari right now!"
fi

echo "==> Launching Equiliser DSP..."
open "${INSTALL_TARGET}"
