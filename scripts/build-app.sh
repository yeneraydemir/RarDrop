#!/usr/bin/env bash
# Builds RarDrop.app (universal: Apple Silicon + Intel).
#
#   ./scripts/build-app.sh            # build into ./build/RarDrop.app
#   ./scripts/build-app.sh --install  # …and copy to /Applications
#   ./scripts/build-app.sh --zip      # …and create ./build/RarDrop-<version>.zip
#
# Set SIGN_IDENTITY="Developer ID Application: …" to sign with your certificate
# (defaults to an ad-hoc signature, fine for local use).

set -euo pipefail

VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build"
APP="$OUT/RarDrop.app"

INSTALL=0
ZIP=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --zip) ZIP=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

cd "$ROOT"

echo "▸ Building release binary (arm64 + x86_64)…"
if swift build -c release --product RarDrop --arch arm64 --arch x86_64 >/dev/null; then
  BIN="$(swift build -c release --product RarDrop --arch arm64 --arch x86_64 --show-bin-path)/RarDrop"
else
  echo "  Universal build failed, building for this Mac only…"
  swift build -c release --product RarDrop
  BIN="$(swift build -c release --product RarDrop --show-bin-path)/RarDrop"
fi

if [ ! -f Resources/AppIcon.icns ]; then
  echo "▸ Generating icon…"
  swift scripts/make-icon.swift Resources/AppIcon.icns
fi

echo "▸ Assembling $APP…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/RarDrop"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp -R Resources/en.lproj Resources/tr.lproj "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Resources/licenses"
cp LICENSE "$APP/Contents/Resources/licenses/RarDrop-LICENSE.txt"
cp Sources/CUnrar/unrar/license.txt "$APP/Contents/Resources/licenses/UnRAR-license.txt"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD_NUMBER/" Resources/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "▸ Signing ($SIGN_IDENTITY)…"
codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"

echo "✓ Built $APP ($(lipo -archs "$APP/Contents/MacOS/RarDrop"))"

if [ "$ZIP" = 1 ]; then
  ZIPFILE="$OUT/RarDrop-$VERSION.zip"
  rm -f "$ZIPFILE"
  ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIPFILE"
  echo "✓ Created $ZIPFILE"
fi

if [ "$INSTALL" = 1 ]; then
  DEST="/Applications/RarDrop.app"
  if pgrep -x RarDrop >/dev/null; then osascript -e 'quit app "RarDrop"' || true; sleep 1; fi
  rm -rf "$DEST"
  ditto "$APP" "$DEST"
  # Register document types with Launch Services so Finder offers RarDrop for .rar files.
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST" || true
  echo "✓ Installed to $DEST"
fi
