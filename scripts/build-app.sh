#!/usr/bin/env bash
# Builds Unpackly.app (universal: Apple Silicon + Intel), sandboxed as the Mac App Store requires.
#
#   ./scripts/build-app.sh              # build ./build/Unpackly.app (ad-hoc signed, for this Mac)
#   ./scripts/build-app.sh --install    # …and copy to /Applications
#   ./scripts/build-app.sh --zip        # …and create ./build/Unpackly-<version>.zip
#   ./scripts/build-app.sh --notarize   # Developer ID signed + notarized zip (no Gatekeeper warning)
#   ./scripts/build-app.sh --appstore   # signed .pkg ready to upload to App Store Connect
#
# Environment:
#   VERSION, BUILD_NUMBER   version strings (default 1.1.0 / timestamp)
#   SIGN_IDENTITY           codesign identity; "-" (ad-hoc) by default
#                           --notarize: "Developer ID Application: Name (TEAMID)"
#                           --appstore: "Apple Distribution: Name (TEAMID)"
#   NOTARY_PROFILE          --notarize: keychain profile created with `xcrun notarytool store-credentials`
#   INSTALLER_IDENTITY      --appstore: "3rd Party Mac Developer Installer: Name (TEAMID)"
#   PROVISIONING_PROFILE    --appstore: path to the Mac App Store .provisionprofile
#   TEAM_ID                 --appstore: your 10-character Apple team ID

set -euo pipefail

VERSION="${VERSION:-1.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
BUNDLE_ID="com.yeneraydemir.Unpackly"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build"
APP="$OUT/Unpackly.app"
ENTITLEMENTS="$ROOT/Resources/Unpackly.entitlements"

INSTALL=0 ZIP=0 NOTARIZE=0 APPSTORE=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --zip) ZIP=1 ;;
    --notarize) NOTARIZE=1; ZIP=1 ;;
    --appstore) APPSTORE=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

fail() { echo "✗ $*" >&2; exit 1; }
if [ "$NOTARIZE" = 1 ]; then
  [ "$SIGN_IDENTITY" != "-" ] || fail "--notarize needs SIGN_IDENTITY=\"Developer ID Application: …\""
  [ -n "${NOTARY_PROFILE:-}" ] || fail "--notarize needs NOTARY_PROFILE (see xcrun notarytool store-credentials)"
fi
if [ "$APPSTORE" = 1 ]; then
  [ "$SIGN_IDENTITY" != "-" ] || fail "--appstore needs SIGN_IDENTITY=\"Apple Distribution: …\""
  [ -n "${INSTALLER_IDENTITY:-}" ] || fail "--appstore needs INSTALLER_IDENTITY"
  [ -f "${PROVISIONING_PROFILE:-}" ] || fail "--appstore needs PROVISIONING_PROFILE=/path/to/profile.provisionprofile"
  [ -n "${TEAM_ID:-}" ] || fail "--appstore needs TEAM_ID"
fi

cd "$ROOT"

echo "▸ Building release binary (arm64 + x86_64)…"
if swift build -c release --product Unpackly --arch arm64 --arch x86_64 >/dev/null 2>&1; then
  BIN="$(swift build -c release --product Unpackly --arch arm64 --arch x86_64 --show-bin-path)/Unpackly"
else
  [ "$APPSTORE" = 0 ] || fail "App Store builds must be universal; universal build failed."
  echo "  Universal build failed, building for this Mac only…"
  swift build -c release --product Unpackly
  BIN="$(swift build -c release --product Unpackly --show-bin-path)/Unpackly"
fi

[ -f Resources/AppIcon.icns ] || swift scripts/make-icon.swift Resources/AppIcon.icns

echo "▸ Assembling $APP…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/licenses"
cp "$BIN" "$APP/Contents/MacOS/Unpackly"
cp Resources/AppIcon.icns Resources/PrivacyInfo.xcprivacy "$APP/Contents/Resources/"
cp -R Resources/en.lproj Resources/tr.lproj "$APP/Contents/Resources/"
cp LICENSE "$APP/Contents/Resources/licenses/Unpackly-LICENSE.txt"
cp Sources/CUnrar/unrar/license.txt "$APP/Contents/Resources/licenses/UnRAR-license.txt"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD_NUMBER/" Resources/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

SIGN_ENTITLEMENTS="$ENTITLEMENTS"
if [ "$APPSTORE" = 1 ]; then
  cp "$PROVISIONING_PROFILE" "$APP/Contents/embedded.provisionprofile"
  # App Store builds also carry the application and team identifiers from the profile.
  SIGN_ENTITLEMENTS="$OUT/appstore.entitlements"
  cp "$ENTITLEMENTS" "$SIGN_ENTITLEMENTS"
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BUNDLE_ID" "$SIGN_ENTITLEMENTS"
  /usr/libexec/PlistBuddy -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$SIGN_ENTITLEMENTS"
fi

echo "▸ Signing ($SIGN_IDENTITY) with App Sandbox…"
TIMESTAMP="--timestamp"
[ "$SIGN_IDENTITY" = "-" ] && TIMESTAMP="--timestamp=none"
codesign --force --options runtime $TIMESTAMP --entitlements "$SIGN_ENTITLEMENTS" --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "✓ Built $APP ($(lipo -archs "$APP/Contents/MacOS/Unpackly"))"

if [ "$ZIP" = 1 ]; then
  ZIPFILE="$OUT/Unpackly-$VERSION.zip"
  rm -f "$ZIPFILE"
  ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIPFILE"
  if [ "$NOTARIZE" = 1 ]; then
    echo "▸ Notarizing (this can take a few minutes)…"
    xcrun notarytool submit "$ZIPFILE" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    rm -f "$ZIPFILE"
    ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIPFILE"
  fi
  echo "✓ Created $ZIPFILE"
fi

if [ "$APPSTORE" = 1 ]; then
  PKG="$OUT/Unpackly-$VERSION.pkg"
  productbuild --component "$APP" /Applications --sign "$INSTALLER_IDENTITY" "$PKG"
  echo "✓ Created $PKG — upload it with the Transporter app or xcrun altool."
fi

if [ "$INSTALL" = 1 ]; then
  DEST="/Applications/Unpackly.app"
  if pgrep -x Unpackly >/dev/null; then osascript -e 'quit app "Unpackly"' || true; sleep 1; fi
  rm -rf "$DEST"
  ditto "$APP" "$DEST"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST" || true
  echo "✓ Installed to $DEST"
fi
