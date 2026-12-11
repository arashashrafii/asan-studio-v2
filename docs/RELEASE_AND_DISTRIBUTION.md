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

The CI and release workflows are in `.github/workflows/`. Release artifacts include the Android APK, an unsigned iOS IPA, the Web bundle with `engine.wasm`, and SHA-256 checksums.

Use a version tag to trigger a release, or select the release workflow under **Actions** and choose **Run workflow**. The workflow needs permission to write release assets.

For signed Android releases, configure `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` as GitHub Actions secrets. The unsigned iOS IPA can be inspected without a paid Apple Developer account. To install it on a device, sign it with a suitable identity and provisioning profile.
