#!/usr/bin/env bash
# Package the Flutter macOS .app bundle as a drag-to-Applications disk image:
#   asan-studio-macos-arm64-<version>.dmg
#
# The .app is copied verbatim (including Contents/Frameworks/
# libasan_hugo.dylib, which desktop preview loads relative to the
# executable) into a staging folder next to an /Applications symlink, and the
# folder is packed with hdiutil (preinstalled on macOS runners, no extra
# tooling required).
#
# Usage: package-macos.sh <.app bundle> <version> <output-dmg>
set -euo pipefail

APP_PATH="${1:?usage: package-macos.sh <.app bundle> <version> <output-dmg>}"
VERSION="${2:?usage: package-macos.sh <.app bundle> <version> <output-dmg>}"
OUT_DMG="${3:?usage: package-macos.sh <.app bundle> <version> <output-dmg>}"

fail() { echo "package-macos: error: $*" >&2; exit 1; }

[ -d "$APP_PATH" ] || fail "app bundle not found: $APP_PATH"
[ -f "$APP_PATH/Contents/Frameworks/libasan_hugo.dylib" ] \
  || fail "embedded Hugo library missing: $APP_PATH/Contents/Frameworks/libasan_hugo.dylib"
command -v hdiutil >/dev/null 2>&1 || fail "hdiutil not found (must run on macOS)"

APP_NAME="$(basename "$APP_PATH")"
mkdir -p "$(dirname "$OUT_DMG")"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -R "$APP_PATH" "$STAGE/$APP_NAME"
ln -s /Applications "$STAGE/Applications"

# UDZO = compressed, seekable read-only image. -volname is what Finder shows.
hdiutil create \
  -volname "Asan Studio" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDZO \
  "$OUT_DMG"

hdiutil verify "$OUT_DMG" >/dev/null || fail "hdiutil verify failed for $OUT_DMG"
hdiutil imageinfo "$OUT_DMG" >/dev/null || fail "hdiutil imageinfo failed for $OUT_DMG"

# Prove the image really contains the app (with the Hugo dylib) and the
# /Applications shortcut for the drag-to-install layout.
MOUNT_POINT="$(mktemp -d)"
hdiutil attach "$OUT_DMG" -readonly -nobrowse -mountpoint "$MOUNT_POINT" >/dev/null
cleanup_mount() { hdiutil detach "$MOUNT_POINT" -quiet || true; }
trap 'cleanup_mount; rm -rf "$STAGE" "$MOUNT_POINT"' EXIT
[ -d "$MOUNT_POINT/$APP_NAME" ] || fail "DMG does not contain $APP_NAME"
[ -f "$MOUNT_POINT/$APP_NAME/Contents/Frameworks/libasan_hugo.dylib" ] \
  || fail "DMG does not contain Contents/Frameworks/libasan_hugo.dylib"
[ -L "$MOUNT_POINT/Applications" ] || fail "DMG does not contain the /Applications symlink"

echo "OK: $OUT_DMG verified (contains $APP_NAME with Frameworks/libasan_hugo.dylib)"
ls -lh "$OUT_DMG"
