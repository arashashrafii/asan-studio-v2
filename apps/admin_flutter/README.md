# Asan Studio — Flutter Dashboard (`apps/admin_flutter`)

A local-first CMS dashboard built with Flutter and Dart. It supports right-to-left layouts, a shared content model, structured editing with `flutter_quill`, offline media management, local previews, static site builds, and ZIP exports.

## Prerequisites

- Flutter SDK `>= 3.29.0`
- Dart SDK `>= 3.5.0`

## Run and build

```bash
cd apps/admin_flutter
flutter pub get

# Run checks
flutter analyze
flutter test

# Run the Web app in a browser
flutter run -d chrome

# Build the Web app for the Go host
dart run tool/configure_runners.dart web
flutter build web --release

# Build the Android APK
dart run tool/configure_runners.dart android
flutter build apk --release
```

The Go Web host serves `apps/admin_flutter/build/web`. Mobile and desktop builds generate static sites and ZIP exports locally. See the [contributor guide](../../CONTRIBUTING.md) for embedded Hugo and asset preparation.

Standalone mode is the default. See the [local Hugo engine and optional sync instructions](../../README.md#3-experimental-local-hugo-engine) for Android and desktop packaging.

## Brand / UI

The application uses its own Material 3 identity (`lib/core/theme/studio_theme.dart`), independently of customer website themes. Editable vector assets are in `assets/branding/` (`asan_studio_icon.svg` and `asan_studio_logo.svg`), while `lib/widgets/asan_studio_logo.dart` paints the brand directly in Flutter. Android, Linux, and web launcher icons use the Asan Studio icon.

