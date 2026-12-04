# Contributing to Asan Studio

## One application across platforms

Flutter owns all CMS state, local storage, setup, rich editing, media resizing, site builds, preview, `.zip` export, and remote publishing workflows across Android, iOS, Desktop, and Web. Every authoring workflow works 100% offline with zero developer backend server.

Keep platform-specific code strictly at integration boundaries such as encrypted credential storage, file pickers, browser popups, OAuth callbacks, S3/FTP browser transport relays, and native FFI libraries. Record differences in capability in the relevant documentation and share the workflow above that boundary.

## Embedded Hugo builds

Static generation runs embedded inside the app across supported platforms using Go templates shared from `apps/site` through `apps/server_go/engine/localhugo`:

- **Android & Desktop:** Compiles `localhugo` via cgo (`libasan_hugo.so`) using `bash tool/build_hugo_engine.sh android|desktop` so Hugo executes in-process through Dart FFI, with `StaticSiteGenerator` as fallback.
- **Flutter Web:** Compiles `localhugo` into Go WebAssembly (`engine.wasm`) executed inside a Web Worker with an in-memory filesystem (`browserfs`), cached for offline use alongside bundled sample assets. Build with `npm ci` at the repository root and `bash tool/build_hugo_engine.sh web` inside `apps/admin_flutter`. Run `npm run test:web-offline` with Chrome installed to verify offline preview navigation, images, and `.zip` export.

Preview, `.zip` export, and remote publishing consume the same in-memory/on-device static file map for the current content snapshot. Building, previewing, and exporting work completely offline; internet connectivity is used only when publishing to the user's chosen host.

## Thin Web Host & Stateless Browser Relay

There is no independent Go CMS database, server-side `content/content.json`, or `hugo` CLI backend.

- Native builds (Android APK, iOS IPA, Desktop) require **no Go HTTP server** at all and talk directly to Cloudflare, GitHub, ArvanCloud, and FTP/FTPS endpoints.
- For **Flutter Web** (`npm start` / `npm run dev` on port `46219` / `3000`), `apps/server_go/cmd/studio` serves only the static `apps/admin_flutter/build/web` bundle alongside stateless same-origin CORS/TCP relays (`/api/cloudflare-oauth/`, `/api/cloudflare-pages/`, `/api/arvan-s3/`, `/api/publish/ftp`) guarded by `Origin` checks. The relay never stores or logs credentials. Loopback Web builds automatically remember host connections in browser storage for the same origin. Hosted Web builds keep credentials in tab memory. In-progress OAuth state and PKCE verifiers remain in tab memory.

See [Publishing](docs/PUBLISHING.md) for host-specific details, incremental sync manifests, and OAuth PKCE settings.

## Sample content

The canonical sample is [Sara Rahanjam's portfolio](apps/admin_flutter/assets/sample/sara_rahanjam.json), bundled inside Flutter. When changing sample images, update explicit asset entries in `apps/admin_flutter/pubspec.yaml` and run the sample and offline browser tests.

## Changes and checks

Keep product behavior in shared Flutter code behind clean interfaces (`StudioLocalStorage`, `StudioApiGateway`, `HostSecretStore`). When updating platform integrations or architecture rules, update implementation, tests (`go test ./...`, `flutter analyze --no-fatal-infos`, `flutter test`), and documentation together.
