#!/usr/bin/env bash
# Installs Unpackly into the Applications folder and registers it with macOS.
#
#   curl -fsSL https://raw.githubusercontent.com/yeneraydemir/RarDrop/main/scripts/install.sh | bash
#   ./scripts/install.sh                      # download and install the latest release
#   ./scripts/install.sh --from Unpackly.app  # install a local build
#
# Uses /Applications, or ~/Applications when this account may not write to /Applications.
# Must stay compatible with bash 3.2, the version macOS ships.

set -euo pipefail

REPO="yeneraydemir/RarDrop"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

WORK=""
STAGED=""
cleanup() {
  if [ -n "$WORK" ]; then rm -rf "$WORK"; fi
  if [ -n "$STAGED" ]; then rm -rf "$STAGED"; fi
}
trap cleanup EXIT

fail() { echo "✗ $*" >&2; exit 1; }

download_latest() {
  local json url digest actual
  WORK="$(mktemp -d)"
  echo "▸ Finding the latest release…"
  json="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest")" || fail "Could not reach GitHub."
  json="$(printf '%s' "$json" | tr ',' '\n')"
  url="$(printf '%s\n' "$json" | sed -n 's/.*"browser_download_url": *"\([^"]*\/Unpackly-[^"]*\.zip\)".*/\1/p' | head -n 1)"
  [ -n "$url" ] || fail "The latest release has no Unpackly zip."
  echo "▸ Downloading ${url##*/}…"
  curl -fL --progress-bar -o "$WORK/Unpackly.zip" "$url"
  # GitHub publishes one SHA-256 digest per asset; ours must be among them.
  digest="$(printf '%s\n' "$json" | sed -n 's/.*"digest": *"sha256:\([0-9a-f]*\)".*/\1/p')"
  actual="$(shasum -a 256 "$WORK/Unpackly.zip" | cut -d ' ' -f 1)"
  printf '%s\n' "$digest" | grep -qx "$actual" || fail "Checksum mismatch, the download is damaged."
  ditto -x -k "$WORK/Unpackly.zip" "$WORK/app"
  SOURCE="$WORK/app/Unpackly.app"
}

quit_running() {
  pgrep -x Unpackly >/dev/null || return 0
  echo "▸ Quitting the running copy…"
  osascript -e 'quit app id "com.yeneraydemir.Unpackly"' >/dev/null 2>&1 || true
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x Unpackly >/dev/null || return 0
    sleep 1
  done
  fail "Unpackly is still running. Quit it and try again."
}

main() {
  SOURCE=""
  case "${1:-}" in
    "") ;;
    --from) SOURCE="${2:-}"; [ -d "$SOURCE" ] || fail "--from needs the path of an Unpackly.app" ;;
    *) fail "Unknown option: $1" ;;
  esac
  [ "$(uname -s)" = Darwin ] || fail "Unpackly runs on macOS only."
  [ "$(sw_vers -productVersion | cut -d . -f 1)" -ge 14 ] || fail "Unpackly needs macOS 14 or later."

  [ -n "$SOURCE" ] || download_latest
  codesign --verify --strict "$SOURCE" || fail "The app's signature is not valid."

  local folder=/Applications
  if [ ! -w "$folder" ] || { [ -e "$folder/Unpackly.app" ] && [ ! -w "$folder/Unpackly.app" ]; }; then
    if [ -e "$folder/Unpackly.app" ]; then
      fail "$folder/Unpackly.app belongs to another user (it was probably installed with the .pkg). Update it with the .pkg, or move it to the Trash first."
    fi
    folder="$HOME/Applications"
    mkdir -p "$folder"
  fi
  local dest="$folder/Unpackly.app"

  quit_running
  echo "▸ Installing to ${dest}…"
  # Copy completely first, then swap, so a failed copy never damages the installed app.
  STAGED="$folder/.Unpackly-installing-$$.app"
  ditto "$SOURCE" "$STAGED"
  rm -rf "$dest"
  mv "$STAGED" "$dest"
  STAGED=""

  # Launchpad, Spotlight and "Open With" pick the app up right away.
  "$LSREGISTER" -f "$dest" || true
  codesign --verify --strict "$dest" || fail "The installed copy is damaged."
  echo "✓ Unpackly is installed: ${dest}"
  if [ -d /Applications/RarDrop.app ]; then
    echo "  The old RarDrop.app is still in Applications; you can move it to the Trash."
  fi
}

# Everything runs from main, so an interrupted curl | bash download does nothing.
main "$@"
