#!/usr/bin/env bash
# Package the Flutter Linux bundle as:
#   * asan-studio-linux-x64-<version>.deb     (Ubuntu/Debian, via dpkg-deb)
#   * asan-studio-linux-x64-<version>.AppImage (portable, via linuxdeploy +
#     appimagetool, assembled without FUSE via --appimage-extract)
#
# The bundle layout produced by `flutter build linux` is preserved exactly in
# both artifacts, because desktop preview loads the embedded Hugo engine
# relative to the executable at `lib/libasan_hugo.so`
# (see apps/admin_flutter/lib/services/local_hugo_engine_native.dart):
#
#   asan_studio                  (executable, bundle root)
#   lib/libasan_hugo.so          (embedded Hugo engine)
#   lib/libflutter_linux_gtk.so  (Flutter engine, from the bundle)
#   data/flutter_assets/...      (app assets, from the bundle)
#
# Usage: package-linux.sh <bundle-dir> <version> <output-dir> [icon-png]
#   <bundle-dir>  directory containing asan_studio, lib/, data/
#                 (build/linux/x64/release/bundle, with libasan_hugo.so
#                 already copied into lib/ by the workflow)
#   <icon-png>    512x512 PNG (default: apps/admin_flutter/linux/runner/
#                 asan_studio_icon.png relative to the repository root)
#
# Environment overrides (mainly for local verification / caching):
#   LINUXDEPLOY_APPIMAGE   path to a linuxdeploy-x86_64.AppImage
#   APPIMAGETOOL_APPIMAGE  path to an appimagetool-x86_64.AppImage
set -euo pipefail

BUNDLE_DIR="${1:?usage: package-linux.sh <bundle-dir> <version> <output-dir> [icon-png]}"
VERSION="${2:?usage: package-linux.sh <bundle-dir> <version> <output-dir> [icon-png]}"
OUT_DIR="${3:?usage: package-linux.sh <bundle-dir> <version> <output-dir> [icon-png]}"
ICON_PNG="${4:-apps/admin_flutter/linux/runner/asan_studio_icon.png}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_FILE="$SCRIPT_DIR/asan-studio.desktop"

# Resolve to absolute paths so later cd/extract steps stay valid.
BUNDLE_DIR="$(cd "$BUNDLE_DIR" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
ICON_PNG="$(cd "$(dirname "$ICON_PNG")" && pwd)/$(basename "$ICON_PNG")"

fail() { echo "package-linux: error: $*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Preconditions: the bundle must carry the embedded Hugo library exactly
# where the FFI loader looks for it. Fail loudly rather than ship a package
# whose preview silently falls back / breaks.
# ---------------------------------------------------------------------------
[ -x "$BUNDLE_DIR/asan_studio" ] || fail "executable missing/not executable: $BUNDLE_DIR/asan_studio"
[ -f "$BUNDLE_DIR/lib/libasan_hugo.so" ] || fail "embedded Hugo library missing: $BUNDLE_DIR/lib/libasan_hugo.so"
[ -d "$BUNDLE_DIR/data/flutter_assets" ] || fail "Flutter assets missing: $BUNDLE_DIR/data/flutter_assets"
[ -f "$ICON_PNG" ] || fail "icon not found: $ICON_PNG"
[ -f "$DESKTOP_FILE" ] || fail "desktop file not found: $DESKTOP_FILE"
command -v dpkg-deb >/dev/null 2>&1 || fail "dpkg-deb not found (install dpkg-dev)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

DEB_NAME="asan-studio-linux-x64-${VERSION}.deb"
APPIMAGE_NAME="asan-studio-linux-x64-${VERSION}.AppImage"

# ---------------------------------------------------------------------------
# .deb (Ubuntu/Debian): bundle under /opt/asan-studio, launcher symlinks in
# /usr/bin. Platform.resolvedExecutable follows /usr/bin/asan-studio back to
# /opt/asan-studio/asan_studio, so the loader-relative lib/ path still works.
# ---------------------------------------------------------------------------
echo "==> Building $DEB_NAME"
PKGROOT="$WORK/pkgroot"
mkdir -p "$PKGROOT/opt/asan-studio" \
         "$PKGROOT/usr/bin" \
         "$PKGROOT/usr/share/applications" \
         "$PKGROOT/usr/share/icons/hicolor/512x512/apps" \
         "$PKGROOT/usr/share/doc/asan-studio" \
         "$PKGROOT/DEBIAN"

cp -R "$BUNDLE_DIR/." "$PKGROOT/opt/asan-studio/"
ln -s /opt/asan-studio/asan_studio "$PKGROOT/usr/bin/asan-studio"
ln -s /opt/asan-studio/asan_studio "$PKGROOT/usr/bin/asan_studio"
cp "$DESKTOP_FILE" "$PKGROOT/usr/share/applications/asan-studio.desktop"
cp "$ICON_PNG" "$PKGROOT/usr/share/icons/hicolor/512x512/apps/asan-studio.png"
# Installed files must be readable/traversable by unprivileged users
# (cp modes depend on the source files and umask).
chmod -R a+rX "$PKGROOT/opt" "$PKGROOT/usr"
chmod a+rx "$PKGROOT/opt/asan-studio/asan_studio"
printf '%s\n' \
  'Asan Studio — offline-first CMS dashboard powered by the embedded Hugo engine.' \
  '' \
  'Editing, preview, ZIP export, and publishing work 100% offline.' \
  > "$PKGROOT/usr/share/doc/asan-studio/README"

INSTALLED_SIZE="$(du -sk --apparent-size "$PKGROOT/opt" "$PKGROOT/usr" | awk '{s+=$1} END {print s}')"
cat > "$PKGROOT/DEBIAN/control" <<EOF
Package: asan-studio
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: amd64
Maintainer: Asan Studio Maintainers
Installed-Size: ${INSTALLED_SIZE}
Depends: libc6 (>= 2.34), libstdc++6, libgcc-s1, libgtk-3-0t64 | libgtk-3-0, libglib2.0-0t64 | libglib2.0-0, liblzma5
Description: Asan Studio — offline-first CMS powered by embedded Hugo
 Offline-first CMS dashboard (Flutter) with the Hugo engine embedded as a
 shared library. Editing, preview, ZIP export, and multi-host publishing
 work entirely offline; no separate hugo binary or server is required.
Homepage: https://github.com/asan-studio/asan-studio
EOF

dpkg-deb --build --root-owner-group "$PKGROOT" "$OUT_DIR/$DEB_NAME"

# Verify the shipped layout before returning success.
DEB_LISTING="$(dpkg-deb -c "$OUT_DIR/$DEB_NAME")"
printf '%s\n' "$DEB_LISTING" | grep -q 'opt/asan-studio/lib/libasan_hugo\.so' \
  || fail "$DEB_NAME does not contain opt/asan-studio/lib/libasan_hugo.so"
printf '%s\n' "$DEB_LISTING" | grep -q 'opt/asan-studio/asan_studio$' \
  || fail "$DEB_NAME does not contain opt/asan-studio/asan_studio"
printf '%s\n' "$DEB_LISTING" | grep -q 'usr/share/applications/asan-studio\.desktop' \
  || fail "$DEB_NAME does not contain the desktop entry"
dpkg-deb -f "$OUT_DIR/$DEB_NAME" Package Version Architecture Depends >/dev/null \
  || fail "$DEB_NAME has no readable control metadata"
echo "OK: $DEB_NAME verified (lib/libasan_hugo.so, executable, desktop entry)"

# ---------------------------------------------------------------------------
# AppImage: linuxdeploy collects the executable's shared-library
# dependencies (GTK stack, Flutter engine) into a throwaway AppDir; we then
# normalize the layout back to the bundle-root layout (executable and lib/
# side by side) so the loader-relative Hugo path keeps working inside the
# AppImage mount, and only then run appimagetool. Neither tool is executed
# via FUSE: both are unpacked with --appimage-extract first.
# ---------------------------------------------------------------------------
echo "==> Building $APPIMAGE_NAME"
TOOLS_DIR="$WORK/tools"
mkdir -p "$TOOLS_DIR"

download_appimage() {
  # $1 = destination path, $2 = url
  echo "Downloading $2"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 -o "$1" "$2"
  else
    wget -O "$1" "$2"
  fi
  chmod +x "$1"
}

extract_appimage() {
  # $1 = appimage path, $2 = extraction dir; echoes inner binary path.
  mkdir -p "$2"
  (cd "$2" && "$1" --appimage-extract >/dev/null)
  case "$(basename "$1")" in
    *linuxdeploy*) echo "$2/squashfs-root/usr/bin/linuxdeploy" ;;
    *)             echo "$2/squashfs-root/usr/bin/appimagetool" ;;
  esac
}

LINUXDEPLOY_APPIMAGE="${LINUXDEPLOY_APPIMAGE:-$TOOLS_DIR/linuxdeploy-x86_64.AppImage}"
if [ ! -f "$LINUXDEPLOY_APPIMAGE" ]; then
  download_appimage "$LINUXDEPLOY_APPIMAGE" \
    "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
fi
APPIMAGETOOL_APPIMAGE="${APPIMAGETOOL_APPIMAGE:-$TOOLS_DIR/appimagetool-x86_64.AppImage}"
if [ ! -f "$APPIMAGETOOL_APPIMAGE" ]; then
  download_appimage "$APPIMAGETOOL_APPIMAGE" \
    "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
fi

LINUXDEPLOY_BIN="$(extract_appimage "$LINUXDEPLOY_APPIMAGE" "$WORK/linuxdeploy-extract")"
APPIMAGETOOL_BIN="$(extract_appimage "$APPIMAGETOOL_APPIMAGE" "$WORK/appimagetool-extract")"
[ -x "$LINUXDEPLOY_BIN" ] || fail "linuxdeploy binary not found after extract: $LINUXDEPLOY_BIN"
[ -x "$APPIMAGETOOL_BIN" ] || fail "appimagetool binary not found after extract: $APPIMAGETOOL_BIN"

# linuxdeploy resolves the desktop file's Icon= name against this file.
cp "$ICON_PNG" "$WORK/asan-studio.png"

COLLECT_APPDIR="$WORK/collect-appdir"
"$LINUXDEPLOY_BIN" \
  --appdir "$COLLECT_APPDIR" \
  --executable "$BUNDLE_DIR/asan_studio" \
  --library "$BUNDLE_DIR/lib/libasan_hugo.so" \
  --desktop-file "$DESKTOP_FILE" \
  --icon-file "$WORK/asan-studio.png"

[ -d "$COLLECT_APPDIR/usr/lib" ] || fail "linuxdeploy did not produce usr/lib under $COLLECT_APPDIR"

# Normalize to the bundle-root layout.
APPDIR="$WORK/AppDir"
mkdir -p "$APPDIR/lib" "$APPDIR/data"
cp -R "$BUNDLE_DIR/data/." "$APPDIR/data/"
cp "$BUNDLE_DIR/asan_studio" "$APPDIR/asan_studio"
chmod +x "$APPDIR/asan_studio"
# Bundle libraries first (libflutter_linux_gtk.so, libasan_hugo.so), then the
# dependencies linuxdeploy collected (GTK/glib stack, ...).
cp -R "$BUNDLE_DIR/lib/." "$APPDIR/lib/"
cp -R "$COLLECT_APPDIR/usr/lib/." "$APPDIR/lib/"
# Re-assert the exact embedded-Hugo library from the bundle (dlopen'ed at
# runtime, so linuxdeploy may or may not have copied it).
cp "$BUNDLE_DIR/lib/libasan_hugo.so" "$APPDIR/lib/libasan_hugo.so"
cp "$DESKTOP_FILE" "$APPDIR/asan-studio.desktop"
cp "$ICON_PNG" "$APPDIR/asan-studio.png"
cat > "$APPDIR/AppRun" <<'EOF'
#!/bin/sh
export LD_LIBRARY_PATH="$APPDIR/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$APPDIR/asan_studio" "$@"
EOF
chmod +x "$APPDIR/AppRun"
# appimagetool refuses to package files other users cannot read.
chmod -R a+rX "$APPDIR"
chmod a+rx "$APPDIR/AppRun" "$APPDIR/asan_studio"

ARCH=x86_64 "$APPIMAGETOOL_BIN" "$APPDIR" "$OUT_DIR/$APPIMAGE_NAME"

# Verify the AppImage contents by extracting it (no FUSE involved).
VERIFY_DIR="$WORK/verify-appimage"
mkdir -p "$VERIFY_DIR"
(cd "$VERIFY_DIR" && "$OUT_DIR/$APPIMAGE_NAME" --appimage-extract >/dev/null)
[ -f "$VERIFY_DIR/squashfs-root/lib/libasan_hugo.so" ] \
  || fail "$APPIMAGE_NAME does not contain lib/libasan_hugo.so"
[ -x "$VERIFY_DIR/squashfs-root/asan_studio" ] \
  || fail "$APPIMAGE_NAME does not contain an executable asan_studio at its root"
[ -x "$VERIFY_DIR/squashfs-root/AppRun" ] \
  || fail "$APPIMAGE_NAME does not contain AppRun"
[ -d "$VERIFY_DIR/squashfs-root/data/flutter_assets" ] \
  || fail "$APPIMAGE_NAME does not contain data/flutter_assets"
echo "OK: $APPIMAGE_NAME verified (lib/libasan_hugo.so, executable, AppRun, assets)"

ls -lh "$OUT_DIR/$DEB_NAME" "$OUT_DIR/$APPIMAGE_NAME"
