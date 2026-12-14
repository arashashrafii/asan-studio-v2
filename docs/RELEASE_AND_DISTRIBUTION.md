# Build, run, and distribute Asan Studio

Asan Studio supports Android, iOS, desktop, and Web. See [Contributing](../CONTRIBUTING.md) for toolchain setup, authorized sample assets, and building embedded Hugo. Flutter handles local editing, media, preview, site generation, and ZIP export. The Go Web host serves the Flutter bundle and provides a stateless browser relay.

## Build locally

Prepare the assets as described in the contributor guide. Build the embedded engine for the target before building the Flutter app.

```bash
cd apps/admin_flutter
flutter pub get
flutter analyze
flutter test

# Build the Android release APK.
bash tool/build_hugo_engine.sh android
dart run tool/configure_runners.dart android
flutter build apk --release
```

The APK is written to `apps/admin_flutter/build/app/outputs/flutter-apk/app-release.apk`. From the repository root, use `npm run build` to build the Web bundle and host, and `npm start` to serve them. The Web bundle lives in `apps/admin_flutter/build/web`.

Desktop builds compile the same embedded engine as a shared library (`bash tool/build_hugo_engine.sh desktop`) and copy it next to the executable, where the FFI loader expects it (`lib/` on Linux, the executable folder on Windows, `Contents/Frameworks/` on macOS):

```bash
cd apps/admin_flutter
flutter pub get

# Linux (requires clang, cmake, ninja, pkg-config, libgtk-3-dev, liblzma-dev)
bash tool/build_hugo_engine.sh desktop
dart run tool/configure_runners.dart linux
flutter build linux --release
cp build/hugo/libasan_hugo.so build/linux/x64/release/bundle/lib/

# Windows (requires Visual Studio 2022 and a MinGW-w64 GCC on PATH for Go cgo)
bash tool/build_hugo_engine.sh desktop
dart run tool/configure_runners.dart windows
flutter build windows --release
cp build/hugo/asan_hugo.dll build/windows/x64/runner/Release/

# macOS (requires Xcode; Apple Silicon hosts build arm64)
bash tool/build_hugo_engine.sh desktop
dart run tool/configure_runners.dart macos
flutter build macos --release
cp build/hugo/libasan_hugo.dylib \
  "build/macos/Build/Products/Release/asan_studio.app/Contents/Frameworks/"
```

## Cloudflare OAuth callback

The registered callback for Web, Android, and iOS is `https://asan-studio.raynab.ir/oauth/callback`. Deploy `oauth/callback/index.html` from the matching release bundle on that domain. In Web builds, the callback returns control to the tab that started sign-in. If communication with the popup is lost, the callback allows the user to copy its URL and finish in the original tab.

For Android App Links and iOS Universal Links, configure the Go Web host to serve `/.well-known/assetlinks.json` and `/.well-known/apple-app-site-association`:

- `ANDROID_SHA256_FINGERPRINTS` contains the SHA-256 fingerprints of the Android signing certificate. To inspect a keystore, use `keytool -list -v -keystore release-keystore.jks`.
- `APPLE_APP_IDS` contains `<TEAM_ID>.com.asanstudio.asanStudio`. It is required for Universal Links and optional when using `ASWebAuthenticationSession` on iOS 17.4 or later.

Android and Linux use `com.asanstudio.asan_studio`. iOS uses `com.asanstudio.asanStudio`. The Flutter version and build number are configured in `pubspec.yaml`, the Node wrapper version is in `package.json`, and Flutter emits the version and build number in `version.json`.

## Run or build the Go Web host

```bash
cd apps/server_go
go test ./...
go run ./cmd/studio
```

To build standalone Web host binaries:

```bash
GOOS=linux GOARCH=amd64 go build -o asan-studio-linux-amd64 ./cmd/studio
GOOS=darwin GOARCH=arm64 go build -o asan-studio-darwin-arm64 ./cmd/studio
GOOS=windows GOARCH=amd64 go build -o asan-studio-windows-amd64.exe ./cmd/studio
```

## Publish a GitHub release

The CI and release workflows are in `.github/workflows/`. The release workflow (`.github/workflows/release.yml`) builds every platform in parallel and publishes one GitHub Release with all assets plus `SHA256SUMS.txt`:

| Platform | Asset |
| --- | --- |
| Android | `asan-studio-android-<version>.apk`, `asan-studio-android-<version>.aab` |
| iOS | `asan-studio-ios-<version>-unsigned.ipa` |
| Linux x64 | `asan-studio-linux-x64-<version>.tar.gz` |
| Windows x64 | `asan-studio-windows-x64-<version>.zip` |
| macOS arm64 | `asan-studio-macos-arm64-<version>.zip` |
| Web | `asan-studio-web-<version>.tar.gz` (bundle with `engine.wasm`) |
| Web host + bundle | `asan-studio-web-host-<linux/darwin/windows>-<amd64/arm64>-<version>.tar.gz` |

Use a version tag (`v*`) to trigger a release, or select the release workflow under **Actions** and choose **Run workflow** (optionally passing a release tag). The workflow needs permission to write release assets. Optional repository variables `CLOUDFLARE_OAUTH_CLIENT_ID`, `CLOUDFLARE_OAUTH_REDIRECT_URI`, `CLOUDFLARE_OAUTH_REDIRECT_HOST`, and `GITHUB_OAUTH_CLIENT_ID` are passed to every Flutter build as `--dart-define`s; the Cloudflare values fall back to the production defaults when unset.

The Web host packages bundle the Flutter Web build with a standalone `asan-studio` binary; extract, run the binary from the package root, and open `http://127.0.0.1:46219`. The macOS app is arm64-only and ad-hoc signed, and the iOS IPA is unsigned. To install it on a device, sign it with a suitable identity and provisioning profile.

For signed Android releases, configure `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` as GitHub Actions secrets. The unsigned iOS IPA can be inspected without a paid Apple Developer account. To install it on a device, sign it with a suitable identity and provisioning profile.
