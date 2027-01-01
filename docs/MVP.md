# MVP Scope

**Status:** Asan Studio runs natively on **Flutter & Dart** (`apps/admin_flutter`) with an **embedded Hugo engine** (`apps/server_go/engine` + `apps/site` Atelier templates) using a single unified content schema. Offline editing, rich text (`flutter_quill`), offline media handling, live preview, embedded Hugo static generation, `.zip` export (`PureDartZip`), and direct multi-host incremental publishing execute from the client app across Android, iOS, Desktop, and Web.

## Goal

Enable a non-technical site owner to create, edit, preview, and publish a personal portfolio or showcase website from a phone or browser without touching Git, terminals, developer environment variables, or self-hosted CMS servers.

## Core Owner Capabilities

- Simple Persian RTL-first dashboard with **Overview**, **Pages**, **Collections**, **Settings & Theme**, and **Publish**.
- Add, edit, reorder, and delete **Pages** (`richText`, `image`, `gallery`, `collectionView` blocks) and **Collections** (**Content** and **Image gallery**) with tags, covers, and galleries.
- Upload JPEG, PNG, or WebP photos from phone or browser, resize automatically in Dart (`OfflineMediaService`), and attach alt text.
- Work completely offline with local persistence (`OfflineStore`), interactive/Hugo preview, and `.zip` export.
- One-tap incremental publishing (sending only added/changed files and cleaning up deleted paths) to **Cloudflare Pages** (zero-config PKCE OAuth), **GitHub Pages**, **ArvanCloud**, or **FTP / FTPS**.

## First-Release Boundaries

- **Bundled theme:** Ships with **Atelier v1.0.0** supporting RTL and LTR (`<html lang dir>`) and customizable design tokens.
- **Standalone client distributions:** Rolling preview outputs: Windows x64 installer EXE, Ubuntu/Debian x64 DEB, portable Linux x64 AppImage, macOS Apple Silicon DMG, Android ARM64 APK, and one Web ZIP (local host and embedded WASM). No IPA or AAB. See [Release policy](RELEASE_AND_DISTRIBUTION.md).
- **Zero independent CMS backend:** No external Go CMS server or `hugo` CLI installation required for end users.
