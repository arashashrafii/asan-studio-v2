# Staged Development Guide

Asan Studio follows an evidence-based staged workflow built strictly around **Flutter & Dart** (`apps/admin_flutter`), **Go** (`apps/server_go`), and **Hugo** (`apps/site`).

## Completed Stages

- **Stage 1 — Flutter Dashboard & Unified Content Schema:**
  - Single unified content schema (`apps/admin_flutter/lib/models/content_v2.dart` & `apps/server_go/internal/domain/content.go`) with Pages, Collections (`content` and `gallery`), Items, structured `RichDocumentV2`, categories/tags, and RTL/LTR `<html lang dir>`.
  - Offline persistence (`OfflineStore`) and local image resizing (`OfflineMediaService`).
- **Stage 2 — Pure-Dart Static Site Generator & PKZIP Exporter:**
  - `StaticSiteGenerator` generates complete Atelier v1.0.0 multi-page sites offline in Dart (`static_site_generator.dart`), packaged via `PureDartZip` (`pure_dart_zip.dart`).
  - Dart runner tooling (`tool/configure_runners.dart`) and standalone Android APK / iOS / Web CI builds (`.github/workflows/ci.yml`, `.github/workflows/release.yml`).
- **Stage 3 — Native Go Desktop Server & Direct Hugo Engine:**
  - `apps/server_go` serves the Flutter Web dashboard, handles `/api/*` and `/api/export/zip`, and executes `hugo` natively (`hugo_builder.go`) over `apps/site/layouts/`.

## Active & Upcoming Stages

1. **Full Go API Parity:** Add native Go endpoints for multipart image upload/processing, `/api/backup`, `/api/backup/restore`, `/api/site/setup`, and `/api/theme/select` to match the full offline Flutter client capability.
2. **Real Device Acceptance:** Run end-to-end usability and `.zip` export tests on physical Android (`asan-studio.apk`) and iOS devices in airplane mode, plus desktop Go binary validation on Windows, macOS, and Linux.
3. **Remote Publishing & Additional Verified Themes:** Implement pure Dart/Go direct API adapters for static hosts and expand [THEME_CONTRACT_V1.md](THEME_CONTRACT_V1.md) for additional verified themes.

## Quality Bar

Every stage requires:
- Passing `flutter analyze` and `flutter test` for `apps/admin_flutter`.
- Passing `go vet ./...` and `go test ./...` for `apps/server_go`.
- Parity across pure-Dart static output (`StaticSiteGenerator`) and Hugo output (`HugoSiteBuilder`), with strict escaping and path-traversal checks.
