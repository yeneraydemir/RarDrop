#!/usr/bin/env bash
# CI check: installs Unpackly for real and verifies that macOS sees it as an installed app.
# Replaces /Applications/Unpackly.app, so it only runs on CI machines.
#
#   ./scripts/check-install.sh pkg      # with build/Unpackly-<version>.pkg
#   ./scripts/check-install.sh script   # with scripts/install.sh and build/Unpackly.app

set -euo pipefail
[ "${CI:-}" = true ] || { echo "This check replaces the installed app; it only runs in CI." >&2; exit 1; }
cd "$(dirname "$0")/.."

APP=/Applications/Unpackly.app
BUILT="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' build/Unpackly.app/Contents/Info.plist)"
sudo rm -rf "$APP"

case "${1:-}" in
  # build/Unpackly.app still exists here, so this also catches a relocatable package.
  pkg) sudo installer -pkg build/Unpackly-*.pkg -target / ;;
  script) ./scripts/install.sh --from build/Unpackly.app ;;
  *) echo "Usage: $0 pkg|script" >&2; exit 1 ;;
esac

[ -d "$APP" ] || { echo "✗ $APP is missing" >&2; exit 1; }
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")" = "$BUILT" ]
codesign --verify --strict --verbose "$APP"

# Launch Services must list the installed copy as an app that opens .rar files.
swift - <<'SWIFT'
import AppKit
import UniformTypeIdentifiers
let app = "/Applications/Unpackly.app"
let byID = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: "com.yeneraydemir.Unpackly").map(\.path)
let forRar = NSWorkspace.shared.urlsForApplications(toOpen: UTType(filenameExtension: "rar")!).map(\.path)
print("Registered:", byID, "\nOpens .rar:", forRar)
exit(byID.contains(app) && forRar.contains(app) ? 0 : 1)
SWIFT

open "$APP"
sleep 5
RUNNING="$(ps -axo comm= | grep -Fx "$APP/Contents/MacOS/Unpackly" || true)"
[ -n "$RUNNING" ] || { echo "✗ The installed app did not start" >&2; exit 1; }
pkill -x Unpackly || true
sleep 1
echo "✓ Installed, registered and running from $APP"
