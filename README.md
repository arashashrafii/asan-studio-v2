<p align="center">
  <img src="apps/admin_flutter/assets/branding/asan_studio_logo.svg" alt="Asan Studio" width="320" />
</p>

# Asan Studio

An **offline-first static website CMS and standalone site builder** with the **Atelier v1.0.0** theme. Editing, local saves, media processing, embedded Hugo builds, interactive previews, and `.zip` exports work 100% offline on device, connecting to the internet only to publish incrementally to the user's chosen host (`Cloudflare Pages`, `GitHub Pages`, `ArvanCloud`, or `FTP / FTPS`).

On first launch, start with an empty site or load Sara Rahanjam's canonical portfolio sample, then customize pages, collections, and images completely offline.

## Stack

- **Standalone App & Builder (`apps/admin_flutter`)**: Cross-platform Flutter app owning local content/media persistence (`OfflineStore`, `OfflineMediaService`), rich-text editing, preview, `.zip` export (`PureDartZip`), encrypted credential storage, and multi-host delta publishing (`Cloudflare Pages`, `GitHub Pages`, `ArvanCloud`, `FTP / FTPS`).
- **Embedded Hugo Engine (`apps/server_go/engine` + `apps/site`)**: Shared Hugo site renderer and **Atelier** Go templates compiled directly into Android/Desktop via Dart FFI (`libasan_hugo.so`) and Flutter Web via WebAssembly (`engine.wasm`) — no external `hugo` CLI or separate CMS backend required.
- **Web Static Host & Stateless Relay (`apps/server_go`)**: Thin Go server (`npm start` / `PORT=46219`) used only to host the Flutter Web bundle and provide stateless same-origin browser relays for OAuth/Pages, ArvanCloud S3, and FTP/FTPS (mobile/desktop apps connect directly without any Go server).

## Quick Start

### 1. Flutter App (Android, iOS, Desktop, Web)

Requires **Flutter `3.50+`**, **Dart `3.12+`**, and **Go `1.25+`** (for compiling embedded Hugo).

```sh
cd apps/admin_flutter
flutter pub get
flutter test

# Android APK with embedded libasan_hugo.so (requires ANDROID_NDK_HOME)
dart run tool/configure_runners.dart android
bash tool/build_hugo_engine.sh android
flutter build apk --release

# Flutter Web bundle with embedded engine.wasm (run npm ci at repo root first)
bash tool/build_hugo_engine.sh web
dart run tool/configure_runners.dart web
flutter build web --release
```

### 2. Local Web Launcher

Run from the repository root (no external `hugo` CLI installation needed):

```sh
npm start
# Serves Flutter Web + embedded Hugo WASM + stateless browser relays at http://localhost:46219
```

See [Contributing](CONTRIBUTING.md) and [Publishing](docs/PUBLISHING.md) for architecture details and host setup.

## Automated GitHub Releases

`.github/workflows/release.yml` publishes these assets when the release build succeeds:

- `asan-studio-android-<version>.apk` (Android APK with embedded Hugo)
- `asan-studio-linux-x64-<version>.deb` and `.AppImage`
- `Asan-Studio-Setup-<version>-x64.exe` (Windows installer)
- `asan-studio-macos-arm64-<version>.dmg` (ad-hoc signed, not notarized)
- `asan-studio-web-<version>.tar.gz` (standalone Flutter Web bundle with `engine.wasm`)
- `asan-studio-web-host-*.tar.gz` (Web bundle and Go host for Linux, macOS, and Windows)
- `SHA256SUMS.txt`

The workflow does not currently produce an iOS IPA. See [Release and Distribution](docs/RELEASE_AND_DISTRIBUTION.md) for packaging notes.
