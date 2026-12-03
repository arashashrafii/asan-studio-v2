# Implementation Roadmap

## Current Architecture Baseline

Asan Studio runs as a pure **Flutter & Dart** offline-first application (`apps/admin_flutter`) paired with an optional native **Go + Hugo** desktop server (`apps/server_go` + `apps/site`) and unified content schema (`content/content.json`).

## Milestones

### 1. Core Architecture & Pure-Dart Offline Static Engine (Completed)
- Flutter & Dart responsive dashboard (`apps/admin_flutter`) with Persian RTL support, `flutter_quill` rich-text editing, `OfflineStore`, and `OfflineMediaService`.
- Unified single content model across Dart (`content_v2.dart`) and Go (`domain/content.go` + `validation.go`).
- Pure-Dart multi-page `StaticSiteGenerator` (`static_site_generator.dart`) and zero-dependency `PureDartZip` (`pure_dart_zip.dart`) for 100% offline site generation and `.zip` export on Android, iOS, Desktop, and Web.
- Native Go stdlib backend (`apps/server_go`) with direct Hugo static site builds (`hugo_builder.go`), `/preview/`, and `/api/export/zip`.
- Pure Go + Flutter/Dart CI and Release workflows (`.github/workflows/ci.yml`, `.github/workflows/release.yml`).

### 2. Go Server Endpoint Parity & Hardening (Next)
- Complete Go backend parity for media upload/processing (`/api/media`), site setup initialization (`/api/site/setup`), theme selection (`/api/theme/select`), and full backup/restore bundles (`/api/backup`, `/api/backup/restore`).
- Expand Go domain validation (`apps/server_go/internal/domain/validation.go`) and `go test ./...` coverage for edge cases.

### 3. Physical Device & Browser Verification
- Execute `flutter analyze`, `flutter test`, and full Android APK / iOS / Flutter Web builds in Flutter CI and on real mobile hardware.
- Verify offline rich-text editing, image resizing, interactive preview, and `.zip` archive extraction on physical Android and iOS devices ([owner test scenario](ISSUE_5_OWNER_TEST.fa.md)).

### 4. Hosting Adapters & Second Verified Theme
- Add and verify direct publishing adapters for GitHub Pages and ArvanCloud. Cloudflare Pages API deployment is now handled by the Dart client.
- Adapt and verify a second theme conforming to [Studio Theme Contract v1](THEME_CONTRACT_V1.md) across both `StaticSiteGenerator` and `apps/site/layouts/`.
