# Issue: Release artifacts per platform (Linux deb/AppImage, Windows exe, macOS dmg, Android APK only; no AAB/iOS)

> Historical implementation record. The current rolling preview policy and asset set supersede this record: see [Release and Distribution](RELEASE_AND_DISTRIBUTION.md). Old Web archives and universal APK are no longer intended public downloads.

**Status:** Implemented and lead-verified locally (2026-12-15, uncommitted):
YAML parses, no `.aab`/`.ipa`/`.zip` artifact references remain in the
workflow, packaging scripts pass shell syntax checks and the Linux
packaging ran end-to-end locally on a synthetic bundle (executor record).
Remaining confirmation: the first real GitHub Release run must confirm
Windows Inno Setup compile/install and macOS `hdiutil` steps in CI.
**Maintainer requirements:** Linux needs an Ubuntu-suitable build or
AppImage; Windows needs an `.exe`; macOS needs the proper Mac extension;
Android gets APK only for now. **No Play Store bundle (AAB)** — maintainer
adds that later. **No iOS output** — maintainer builds/submits iOS
themselves later.

## Current workflow (`.github/workflows/release.yml`, verified by lead)

| Job | Current published asset | Disposition |
|---|---|---|
| Web | `asan-studio-web-<ver>.tar.gz` | keep |
| Web host (3 OS) | `asan-studio-web-host-<os>-<ver>.tar.gz` | keep |
| Android | `.apk` **and** `.aab` (`flutter build appbundle` + cp of `app-release.aab`, upload `release-artifacts/*`) | APK only; **remove appbundle build and .aab publishing** |
| iOS | `asan-studio-ios-<ver>-unsigned.ipa` (whole job + release-notes row + `needs` entry) | **remove job and asset entirely** |
| Linux | `asan-studio-linux-x64-<ver>.tar.gz` (raw bundle) | **replace** with Ubuntu `.deb` and/or `.AppImage` |
| Windows | `asan-studio-windows-x64-<ver>.zip` (Release dir incl. `asan_studio.exe`) | **replace** with `.exe` installer |
| macOS | `asan-studio-macos-arm64-<ver>.zip` (.app bundle) | **replace** with `.dmg` |

The Go Hugo engine library is already copied into each bundle by the
workflow (Linux `bundle/lib/`, Windows runner dir, macOS `Frameworks/`,
Android jniLibs, Web `web/hugo/`) — packaging must preserve that layout
exactly, or desktop preview breaks (loader paths in
`local_hugo_engine_native.dart`: macOS `../Frameworks/libasan_hugo.dylib`,
Linux `lib/libasan_hugo.so` relative to the executable).

## Acceptance criteria

1. **Linux:** release publishes `asan-studio-linux-x64-<ver>.deb`
   (amd64, installable on Ubuntu/Debian: executable, `lib/libasan_hugo.so`,
   flutter assets, desktop entry + icon, dependencies declared) **and/or**
   `asan-studio-linux-x64-<ver>.AppImage`; at minimum one Ubuntu-suitable
   artifact must exist, AppImage preferred as the primary download. Raw
   `.tar.gz` bundle is dropped unless the executor documents why both are
   needed. CI must not depend on FUSE (use `--appimage-extract-and-run` or
   equivalent) and must fail if `libasan_hugo.so` is missing from the
   package.
2. **Windows:** release publishes a single installer
   `Asan-Studio-Setup-<ver>-x64.exe` (Inno Setup or equivalent available on
   the GitHub windows runner: installs `asan_studio.exe` + `asan_hugo.dll`,
   Start-menu/desktop shortcuts, working uninstaller). The `.zip` is
   dropped.
3. **macOS:** release publishes `asan-studio-macos-arm64-<ver>.dmg`
   (drag-to-Applications layout containing the ad-hoc signed `.app` with
   `libasan_hugo.dylib` in Frameworks). The `.zip` is dropped.
4. **Android:** only `asan-studio-android-<ver>.apk` is built/published;
   the `flutter build appbundle` step and `.aab` copy are removed.
5. **iOS:** the `build-flutter-ios-app` job, its artifact upload, its
   entry in the release job's `needs`, and its release-notes row are
   removed. The workflow name/notes must not claim iOS output.
6. Release-notes asset table and `docs/RELEASE_AND_DISTRIBUTION.md` (+
   `docs/MVP.md` distribution list if it claims an IPA) match the new
   artifact set exactly. SHA256SUMS generation keeps working over the new
   files. Workflow still passes YAML sanity (e.g. `actionlint` if
   available, or careful review) and every referenced path exists.
7. Web and web-host jobs unchanged (except release-notes accuracy).

## Notes for executor

- Prefer tooling available on stock GitHub runners: `dpkg-deb` or `fpm`
  for `.deb`; `linuxdeploy` (AppImage download) for AppImage assembly from
  the Flutter bundle; Inno Setup via `choco install innosetup` (or
  `winget`) with a committed `.iss` script under `.github/` or
  `apps/admin_flutter/windows/`; `create-dmg` or `hdiutil` for `.dmg`
  (preinstalled on macOS runners — `hdiutil` is fine and avoids new deps).
- Keep versions-parameterized names using the existing
  `needs.prepare.outputs.version`. Verify with `ls`/`file`/`dpkg-deb -c`
  style checks in-workflow where cheap.
- Do not touch app Dart/Go code. Scope: `.github/workflows/release.yml`,
  new packaging scripts/config under `.github/` (or tool/), docs.
- Record in this file: final asset table, tools chosen, and how each
  package was verified (you cannot run GitHub Actions locally — validate
  packaging steps that can run locally, e.g. build the `.deb` from a local
  bundle if present, and clearly state what remains CI-only).

## Implementation record (executor, 2026-12-15)

### Final published asset table

| Platform | Asset(s) | Notes |
|---|---|---|
| Android | `asan-studio-android-<version>.apk` | APK only; no `.aab` |
| Linux x64 | `asan-studio-linux-x64-<version>.deb` **and** `asan-studio-linux-x64-<version>.AppImage` | Both published (deb = Ubuntu/Debian install, AppImage = portable primary download); raw `.tar.gz` dropped |
| Windows x64 | `Asan-Studio-Setup-<version>-x64.exe` | Single Inno Setup installer; `.zip` dropped |
| macOS arm64 | `asan-studio-macos-arm64-<version>.dmg` | Drag-to-Applications image; `.zip` dropped |
| iOS | — | No job, no IPA (maintainer builds iOS themselves later) |
| Web | `asan-studio-web-<version>.tar.gz` | Unchanged |
| Web host | `asan-studio-web-host-*.tar.gz` (5 targets) | Unchanged |

`SHA256SUMS.txt` generation in the publish job is unchanged and now hashes
these files.

### Tools chosen per platform

- **Linux:** `.github/packaging/package-linux.sh` — `dpkg-deb` (stock on
  Ubuntu runners) for the `.deb` (bundle in `/opt/asan-studio`, `asan-studio`
  + `asan_studio` symlinks in `/usr/bin`, desktop entry + 512px icon,
  declared GTK/glib/libstdc++ dependencies); linuxdeploy + appimagetool
  (downloaded AppImages, unpacked with `--appimage-extract` — no FUSE) for
  the AppImage. Shared `.github/packaging/asan-studio.desktop` (icon:
  committed `linux/runner/asan_studio_icon.png`).
- **Windows:** Inno Setup 6 via `choco install innosetup`, script
  `.github/packaging/asan-studio-setup.iss` (per-user install to
  `%LOCALAPPDATA%\Programs\Asan Studio`, Start-menu + optional desktop
  shortcut, standard uninstaller, `asan_hugo.dll` installed beside
  `asan_studio.exe`).
- **macOS:** stock `hdiutil` via `.github/packaging/package-macos.sh`
  (UDZO image: `.app` + `/Applications` symlink). The workflow keeps its
  existing ad-hoc `codesign` of the dylib and now also re-signs the `.app`.
- **Android:** unchanged APK build; the `flutter build appbundle` step, the
  `.aab` copy, and the broader upload glob are removed (upload is now
  `release-artifacts/*.apk`).
- **iOS:** the whole `build-flutter-ios-app` job (48 lines), its `needs`
  entry, its release-notes row, and "iOS" in the workflow name are removed
  (an explanatory `# No iOS job…` comment remains in the YAML).

### Embedded-Hugo layout preservation

- Linux `.deb`: `/opt/asan-studio/asan_studio` with
  `/opt/asan-studio/lib/libasan_hugo.so`; the `/usr/bin` launchers are
  symlinks, and `Platform.resolvedExecutable` resolves to the real path, so
  the loader's `<exe-dir>/lib/libasan_hugo.so` lookup still hits.
- Linux AppImage: linuxdeploy's standard `usr/bin`/`usr/lib` AppDir layout
  would break that relative path (the exe would sit in `usr/bin/`), so the
  packaging script uses linuxdeploy only to *collect* dependencies and then
  normalizes the AppDir back to the bundle-root layout the Flutter bundle
  ships with: `asan_studio`, `lib/` (bundle libs incl. `libasan_hugo.so` +
  collected GTK/glib deps), `data/flutter_assets/`, `AppRun`
  (`LD_LIBRARY_PATH=$APPDIR/lib`, then exec).
- Windows: `asan_hugo.dll` is copied beside `asan_studio.exe` in the
  Release dir before Inno Setup packages that directory verbatim.
- macOS: `libasan_hugo.dylib` stays in `Contents/Frameworks/`; the DMG
  contains the `.app` unchanged plus an `/Applications` symlink.

`package-linux.sh` fails the job if `lib/libasan_hugo.so`, the executable,
or `data/flutter_assets` is missing from the bundle, and re-verifies each
finished artifact (deb: `dpkg-deb -c`/`-f`; AppImage: `--appimage-extract`
then checks for `lib/libasan_hugo.so`, root `asan_studio`, `AppRun`,
assets). `package-macos.sh` likewise fails if the dylib is missing and
verifies the mounted DMG contents.

### Verification performed locally (this Linux machine)

- `release.yml` parses as YAML (PyYAML) and passes `actionlint` v1.7.12
  with no findings in the changed jobs — the only report is the
  pre-existing `vars.GITHUB_OAUTH_CLIENT_ID` naming note on line 28
  (untouched by this change). `bash -n` passes for both packaging scripts.
- `package-linux.sh` was run end-to-end against a synthetic bundle
  (gcc-built stand-in executable + the real locally built
  `libasan_hugo.so` + `data/flutter_assets/`): it produced
  `asan-studio-linux-x64-9.9.9-test.deb` and `.AppImage`.
  `dpkg-deb -I` shows `Package: asan-studio`, `Architecture: amd64`, and the
  declared `Depends:`; `dpkg-deb -c` shows
  `./opt/asan-studio/asan_studio`, `./opt/asan-studio/lib/libasan_hugo.so`,
  both `/usr/bin` symlinks, the desktop entry, and the icon. The AppImage
  extracted cleanly (`--appimage-extract`) with the expected root layout,
  and `--appimage-extract-and-run` executed the bundled program. A negative
  test (bundle without `libasan_hugo.so`) fails with exit 1 and a clear
  error. This run also caught and fixed a real bug: non-0644 file modes in
  the AppDir made appimagetool refuse to package (script now
  `chmod -R a+rX` on the staged trees).
- No local Linux Flutter bundle exists under `apps/admin_flutter/build/`
  (only web/hugo test outputs), and local Flutter cannot run in the agent
  sandbox (writes to the SDK cache outside the workspace are denied), so
  the packaging was validated with the synthetic bundle above rather than a
  real `flutter build linux` output.

### CI-only (cannot be verified locally — first release run must confirm)

- Windows: `choco install innosetup` + ISCC compile of the `.iss`
  (path/icon resolution, `x64compatible` directives, installer actually
  installs/uninstalls with the DLL beside the exe).
- macOS: `hdiutil create/verify/attach` in `package-macos.sh` and the
  added whole-app `codesign` re-seal after injecting the dylib.
- Linux with the *real* Flutter bundle: linuxdeploy dependency collection
  for the GTK/Flutter engine libraries (the synthetic binary only links
  libc, which linuxdeploy blacklists) and launching the real app from the
  `.deb` / AppImage on a clean Ubuntu.
- linuxdeploy/appimagetool are fetched from their `continuous` release
  channels at packaging time (pinned URLs, unpinned upstream builds) —
  same pattern as many projects, but a broken upstream build would fail
  the Linux job loudly rather than silently.

### Docs updated

- `.github/workflows/release.yml` release-notes table + install notes.
- `docs/RELEASE_AND_DISTRIBUTION.md` asset table and install prose
  (IPA/AAB/tar.gz/zip claims removed; packaging scripts documented).
- `docs/MVP.md` standalone-distributions line (IPA claim replaced with the
  new asset set).
- Out of scope and untouched: `docs/VISION.md` / `docs/ARCHITECTURE.md`
  still describe iOS as an app platform in capability terms (not as a
  release-workflow output).

No Dart/Go app code was touched, and nothing was committed.
