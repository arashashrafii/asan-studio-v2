# Build, run, and distribute Asan Studio

Asan Studio supports Android, desktop, and Web in release builds (iOS builds are produced separately by the maintainer; the release workflow publishes no IPA or Play Store bundle). See [Contributing](../CONTRIBUTING.md) for toolchain setup, authorized sample assets, and building embedded Hugo. Flutter handles local editing, media, preview, site generation, and ZIP export. The Go Web host serves the Flutter bundle and provides a stateless browser relay.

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
flutter build apk --release --split-per-abi
```

The ARM64 APK is written to `apps/admin_flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Split output avoids bundling unused CPU architectures. From the repository root, use `npm run build` to build the Web bundle and host, and `npm start` to serve them. The Web bundle lives in `apps/admin_flutter/build/web`.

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

## Host connections and Android signing

Cloudflare uses a scoped API token; no fixed-domain OAuth callback is needed.
See [Publishing](PUBLISHING.md) and [the Cloudflare connection decision](ISSUE_CLOUDFLARE_AUTH_NO_FIXED_DOMAIN.md).
GitHub sign-in on Web requires the local Go relay at a loopback origin; native
clients connect directly. Official preview builds use the project-owned public
client ID bundled in source. For a deliberately custom app, provide a nonempty
client ID with the documented Dart build define; do not override it with an
empty value.

Android and Linux use `com.asanstudio.asan_studio`; iOS uses
`com.asanstudio.asanStudio`. The internal build version is in Flutter's
`pubspec.yaml`; preview build identifiers are recorded in release notes.
A new Android installation must use the same signing certificate for in-place
updates. The workflow can use previously configured signing secrets; without
them a debug-signed preview has no guaranteed upgrade compatibility across
builds. Do not delete installed app data to bypass an update mismatch.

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

## Rolling preview release policy (owner decision, 2027-01-01)

No release is stable until the owner explicitly approves stable versioning.
Until then, the public Releases page should contain only the current preview,
not an accumulation of test builds. Git history and source tags are preserved.

The manual workflow `.github/workflows/release.yml` builds the following
**six** user-facing packages and stages a draft marked pre-release, with a
unique traceable preview tag and exact source commit. A tag push cannot
publish a release. There is no stable-publishing path in this workflow.
The build version remains the internal Flutter/package version; it does not
announce stable status. The pipeline rejects missing, empty or extra files.

| Platform | Filename |
| --- | --- |
| Windows x64 | `Asan-Studio-Windows-x64-Setup.exe` |
| Ubuntu/Debian x64 | `Asan-Studio-Linux-x64.deb` |
| Portable Linux x64 | `Asan-Studio-Linux-x64.AppImage` |
| macOS Apple Silicon | `Asan-Studio-macOS-arm64.dmg` |
| Android ARM64 | `Asan-Studio-Android-arm64.apk` |
| Web | `Asan-Studio-Web.zip` |

GitHub adds source ZIP/tar archives separately; do not upload duplicates.
Checksums are in the release notes, not a seventh download. Web ZIP includes
one Flutter bundle with embedded Hugo WASM and hosts for Linux amd64/arm64,
macOS amd64/arm64, and Windows amd64. Extract the entire ZIP, run the matching
launcher and open `http://127.0.0.1:46219`. The packaged host binds loopback
only; hosted deployments and their existing bind default are unchanged.
No additional server, Go, Flutter or Node installation is needed for local use.
A raw static bundle alone cannot provide the local GitHub Device Flow relay.
Use the same origin to preserve browser storage.

Android builds split APKs but distribute only ARM64, explicitly identified.
The old universal APK contained ARMv7, ARM64 and x64 native libraries and
was roughly three times larger; other CPU targets require a different build.
Android upgrades require compatible signing and version codes; never advise
uninstalling an existing app without a backup. Production signing is not
assumed. Windows is unsigned; the macOS DMG is Apple Silicon and ad-hoc signed,
not notarized. Do not claim Intel support for that desktop package, or
compatibility with all Linux distributions. iOS/TestFlight/App Store signing
and eligibility are a later feasibility decision; no AAB or IPA is published now.

### Promote a verified candidate, then retire superseded previews

1. Run the manual workflow only from the intended reviewed commit. Check
   source SHA, all platform job outcomes, download integrity, private-asset
   exclusion and actual install/launch/embedded-engine smoke evidence.
2. Review the draft and its six assets; confirm the target commit and
   checksums. A failed build, missing asset, unverified signing or unresolved
   functional blocker is not a reason to replace the available preview.
3. With maintainer authorization, publish the draft as **pre-release** (never
   Latest/stable); verify all six downloadable assets and their hashes from
   the actual release page. Then retire only the explicitly superseded release
   records, preserving source tags and commits. Verify the public list contains
   one current preview and no release marked stable. Do not delete older
   releases first, or blindly delete all releases/tags. A short overlap during
   the verified replacement is intentional. Do not leave unused draft
   candidates indefinitely.
4. Once the owner approves the first stable version, explicitly update this
   policy and publication workflow for stable versioned releases. Until then
   keep the same single-preview convention.

The existing packaging scripts create DEB/AppImage, Inno Setup EXE, and DMG.
The Web ZIP packager verifies the extracted local host serves the HTML and
embedded WASM on loopback, with the origin guard intact. The final asset
validator checks the exact approved file set and records SHA-256 in notes.
The actual platform builds, installer launch tests, real phone sign-in,
notarization/signing status, and release availability must be verified before
a candidate is declared usable.
