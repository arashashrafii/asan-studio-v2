# Architecture

**Status:** Asan Studio is an offline-first static website CMS and standalone static site builder powered by **Flutter & Dart** and an **embedded Hugo engine** compiled from Go (`apps/server_go/engine`) + shared **Atelier v1.0.0** layouts (`apps/site`). Content editing, local storage, media resizing, embedded Hugo rendering, interactive previews, and `.zip` archive export all execute locally across **Android**, **iOS**, **Desktop**, and **Web**.

## Boundaries

1. **CMS UI & Local Ownership (`apps/admin_flutter`):** Responsive RTL-first Flutter application managing all editing, validation (`content_v2.dart`), local storage (`OfflineStore`), image processing (`OfflineMediaService`), preview (`PreviewScreen` / `SitePreviewView` / `HugoPreviewFrame`), `.zip` export (`PureDartZip`), encrypted credential storage (`HostSecretStore`), and multi-host incremental publishing.
2. **Embedded Hugo Engine (`apps/server_go/engine/localhugo` + `apps/site`):** Embeds the Atelier Go templates (`apps/site/templates.go`, `layouts/`, `hugo.json`) directly into the app:
   - Compiled to `libasan_hugo.so` for Android and Desktop via Dart FFI (`local_hugo_engine_native.dart`).
   - Compiled to `engine.wasm` for Flutter Web inside a Web Worker with an in-memory filesystem (`local_hugo_engine_web.dart`).
   - Embedded Hugo is the only renderer: when the engine is unavailable or a build fails, the app surfaces a localized engine error and caches no substitute output (there is no Dart fallback renderer).
3. **Web Host & Stateless Browser Relay (`apps/server_go`):** Thin Go standard-library HTTP server used **only** for hosting Flutter Web (`apps/admin_flutter/build/web`) and relaying browser requests that face CORS or raw-socket restrictions (`/api/cloudflare-oauth/`, `/api/cloudflare-pages/`, `/api/arvan-s3/`, `/api/publish/ftp`). It stores no CMS content, user data, or credentials.
4. **Static Hosts:** Cloudflare Pages, GitHub Pages, ArvanCloud Object Storage, or FTP/FTPS host only the generated static files with zero server-side CMS runtime or database.

Data flow:
**Flutter Editor -> Dart Validation & Local Save -> Embedded Hugo Engine (`libasan_hugo.so` / `engine.wasm`) -> Live Preview / `.zip` Export / Multi-Host Incremental Publisher -> Static Host**

## Installation & Distribution Model

- **Android & iOS Apps:** Standalone native releases (`asan-studio.apk` bundling `libasan_hugo.so`, `asan-studio-unsigned.ipa`) that run completely offline and connect directly to remote hosts only during publishing.
- **Flutter Web Dashboard:** Compiled via `flutter build web --release` (with `engine.wasm`) and optionally served via `apps/server_go` with stateless CORS/TCP relays.

## Security and Reliability

- **No Secrets in Client Bundles or Server Logs:** Hosting tokens are stored locally using OS-backed encryption (Android Keystore AES-GCM / Keychain) on native platforms and same-origin browser storage on loopback Web builds. Hosted Web keeps credentials in tab-scoped memory. The Web relay forwards Authorization headers statelessly without persistence or logging.
- **Strict Input & Archive Safety:** Validates UUIDs, slugs, reserved routes, media paths, rich-text structures, safe URL schemes (`http`, `https`, `mailto`, `tel`, `/`), and Zip Slip traversal (`PureDartZip.validateEntryPath()`).
- **Origin & SSRF Protections:** Non-GET/HEAD requests to Web relays require matching `Origin` / `X-Forwarded-Host` headers, and S3/FTP relays block loopback/private targets on public handlers.
