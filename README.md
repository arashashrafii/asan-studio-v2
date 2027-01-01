<p align="center">
  <img src="apps/admin_flutter/assets/branding/asan_studio_logo.svg" alt="Asan Studio" width="320" />
</p>

# Asan Studio

An **offline-first static website CMS and standalone site builder** with the **Atelier v1.0.0** theme. Editing, local saves, media processing, embedded Hugo builds, interactive previews, and `.zip` exports work 100% offline on device, connecting to the internet only to publish incrementally to the user's chosen host (`Cloudflare Pages`, `GitHub Pages`, `ArvanCloud`, or `FTP / FTPS`).

Start with an empty site or load the available public theme sample, then customize pages, collections, and images completely offline. Authorized private builds can include their separately permitted sample assets.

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
flutter build apk --release --split-per-abi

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

## Downloads (rolling preview)

Until the maintainer explicitly approves the first stable release, there is
one current preview on [GitHub Releases](https://github.com/arashashrafii/asan-studio-v2/releases).
The preview workflow prepares a draft; it never automatically publishes a
stable release. Download only the file for your platform:

- Windows x64: `Asan-Studio-Windows-x64-Setup.exe`
- Ubuntu/Debian x64: `Asan-Studio-Linux-x64.deb`
- Other compatible Linux x64 distributions: `Asan-Studio-Linux-x64.AppImage`
- macOS Apple Silicon: `Asan-Studio-macOS-arm64.dmg`
- Android ARM64: `Asan-Studio-Android-arm64.apk`
- Web: `Asan-Studio-Web.zip` (extract, launch the included local host, open the browser)

These are intended preview outputs, not a claim that they have all already
been published. GitHub automatically provides source archives. Checksum hashes
are in the release notes. Windows and macOS previews are not production
signed/notarized; iOS distribution is deferred. See
[Release and Distribution](docs/RELEASE_AND_DISTRIBUTION.md).
