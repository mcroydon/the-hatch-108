#!/usr/bin/env bash
set -euo pipefail

# Reusable cross-platform release builder for THE HATCH: 108
# Produces:
#   builds/TheHatch108-macos-universal.zip  (Developer ID signed; notarized if NOTARY_PROFILE is set)
#   builds/TheHatch108-windows-x86_64.zip
#   builds/TheHatch108-linux-x86_64.tar.gz
#   builds/TheHatch108-web.zip              (ready for itch.io HTML5 upload)
#
# Optional environment variables:
#   GODOT_BIN          Path to Godot 4 binary (default: godot)
#   CODESIGN_IDENTITY  macOS Developer ID identity (e.g. "Developer ID Application: Your Name (YOUR_TEAM_ID)")
#   NOTARY_PROFILE     Keychain profile name created via `xcrun notarytool store-credentials <profile>`
#   SKIP_SIGN          Set to 1 to skip macOS Developer ID signing (e.g., on Linux CI)

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
SKIP_SIGN="${SKIP_SIGN:-0}"

cd "$ROOT_DIR"

echo "==> Running headless unit tests..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --script res://tests/test_countdown_engine.gd

echo "==> Preparing builds/ directories..."
rm -rf "$ROOT_DIR/builds"
mkdir -p "$ROOT_DIR/builds"/{macos,windows,linux,web}
touch "$ROOT_DIR/builds/.gdignore"

echo "==> Exporting macOS Universal (.app)..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "macOS" "$ROOT_DIR/builds/macos/The Hatch 108.app"

if [[ "$(uname -s)" == "Darwin" && "$SKIP_SIGN" != "1" && -n "$CODESIGN_IDENTITY" ]]; then
  echo "==> Code-signing macOS app with Hardened Runtime ($CODESIGN_IDENTITY)..."
  # Sign any nested dylibs/frameworks first, then the outer app bundle
  find "$ROOT_DIR/builds/macos/The Hatch 108.app/Contents" \( -name "*.dylib" -o -name "*.framework" \) -print0 | \
    while IFS= read -r -d '' item; do
      codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$item"
    done
  codesign --force --deep --options runtime --timestamp \
    --entitlements "$ROOT_DIR/tools/macos.entitlements" \
    --sign "$CODESIGN_IDENTITY" \
    "$ROOT_DIR/builds/macos/The Hatch 108.app"

  echo "==> Verifying macOS signature..."
  codesign --verify --deep --strict --verbose=2 "$ROOT_DIR/builds/macos/The Hatch 108.app"

  echo "==> Packaging macOS .zip with ditto (preserving symlinks/signatures)..."
  ditto -c -k --sequesterRsrc --keepParent \
    "$ROOT_DIR/builds/macos/The Hatch 108.app" \
    "$ROOT_DIR/builds/TheHatch108-macos-universal.zip"

  if [[ -n "$NOTARY_PROFILE" ]]; then
    echo "==> Submitting macOS zip for Apple notarization (profile: $NOTARY_PROFILE)..."
    xcrun notarytool submit "$ROOT_DIR/builds/TheHatch108-macos-universal.zip" \
      --keychain-profile "$NOTARY_PROFILE" --wait
    echo "==> Stapling notarization ticket to .app..."
    xcrun stapler staple "$ROOT_DIR/builds/macos/The Hatch 108.app"
    xcrun stapler validate "$ROOT_DIR/builds/macos/The Hatch 108.app"
    rm -f "$ROOT_DIR/builds/TheHatch108-macos-universal.zip"
    ditto -c -k --sequesterRsrc --keepParent \
      "$ROOT_DIR/builds/macos/The Hatch 108.app" \
      "$ROOT_DIR/builds/TheHatch108-macos-universal.zip"
    echo "==> macOS build signed, notarized, and stapled!"
  else
    echo "NOTE: Set NOTARY_PROFILE=<keychain-profile> to automatically notarize & staple macOS builds."
  fi
else
  echo "==> Packaging unsigned macOS zip..."
  (cd "$ROOT_DIR/builds/macos" && zip -r -y "$ROOT_DIR/builds/TheHatch108-macos-universal.zip" "The Hatch 108.app")
fi

echo "==> Exporting Windows x86_64 (.exe)..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "Windows Desktop" "$ROOT_DIR/builds/windows/TheHatch108.exe"
cp "$ROOT_DIR/LICENSE" "$ROOT_DIR/THIRD_PARTY_LICENSES.md" "$ROOT_DIR/builds/windows/"
(cd "$ROOT_DIR/builds/windows" && zip -r "$ROOT_DIR/builds/TheHatch108-windows-x86_64.zip" .)

echo "==> Exporting Linux x86_64..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "Linux" "$ROOT_DIR/builds/linux/TheHatch108.x86_64"
chmod +x "$ROOT_DIR/builds/linux/TheHatch108.x86_64"
cp "$ROOT_DIR/LICENSE" "$ROOT_DIR/THIRD_PARTY_LICENSES.md" "$ROOT_DIR/builds/linux/"
(cd "$ROOT_DIR/builds/linux" && tar -czf "$ROOT_DIR/builds/TheHatch108-linux-x86_64.tar.gz" .)

echo "==> Exporting Web (HTML5 for itch.io)..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "Web" "$ROOT_DIR/builds/web/index.html"
(cd "$ROOT_DIR/builds/web" && zip -r "$ROOT_DIR/builds/TheHatch108-web.zip" .)

echo ""
echo "==> Release artifacts created in $ROOT_DIR/builds/:"
ls -lh "$ROOT_DIR/builds/"*.zip "$ROOT_DIR/builds/"*.tar.gz
