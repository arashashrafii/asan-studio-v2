# Asan Studio engineering rules

Read [CONTRIBUTING.md](CONTRIBUTING.md) before changing architecture, setup, configuration, or platform behavior. It is the shared source of project rules for contributors and agents.

- Keep Flutter as the single local-first owner of CMS storage, sample initialization, editing, preview, `.zip` export, and multi-host incremental publishing on Web, Android, and iOS.
- Do not maintain an independent Go CMS/sync server or require the `hugo` CLI binary. Go is compiled only as the embedded Hugo engine library (`apps/server_go/engine`) and, for Web deployments only, a thin stateless Web host and browser CORS/TCP relay (`apps/server_go/cmd/studio`).
- Build with embedded Hugo only (`libasan_hugo.so` on native platforms, `engine.wasm` on Web); there is no other renderer. If the embedded engine is unavailable or fails, surface a clear localized error and cache no substitute output. Use the same generated files for preview, `.zip` export, and publishing, and keep build, preview, and ZIP export 100% offline.
- Keep Sara Rahanjam (`apps/admin_flutter/assets/sample/sara_rahanjam.json`) in the private Artist repository as the single canonical sample bundled with authorized Flutter builds.
- Keep Cloudflare publishing automatic: scoped API Token connection (the only Cloudflare connection method; no fixed-domain OAuth app, redirect URI, or PKCE flow), automatic destination derivation from the site name, and incremental delta publishing across all supported hosts (`Cloudflare Pages`, `GitHub Pages`, `ArvanCloud`, `FTP / FTPS`).
- Keep hosting tokens and credentials encrypted locally on native platforms (Android Keystore / Keychain), in the same browser automatically for loopback Web origins and in tab memory for hosted Web, and out of server storage and logs.
- Keep platform differences at integration boundaries and document their impact.
- Change a project rule only when the maintainer explicitly requests a change to that rule. Update the implementation, tests, and contributor guide together.
